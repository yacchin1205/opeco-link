package mcpserver

import (
	"context"
	"encoding/json"
	"fmt"
	"strings"
	"sync"
	"time"

	"github.com/modelcontextprotocol/go-sdk/mcp"

	"opeco.link/internal/notify"
)

type hookState struct {
	mu             sync.Mutex
	seenSession    string
	seenThrough    int64
	statusSession  string
	status         string
	statusObserved time.Time
	statusUpdated  time.Time
	statusWarned   time.Time
}

type hookInput struct {
	Event          string `json:"event" jsonschema:"Hook event: UserPromptSubmit, PostToolUse or Stop"`
	StopHookActive bool   `json:"stop_hook_active,omitempty" jsonschema:"Pass stop_hook_active for Stop to prevent repeated continuation"`
	WithoutSession string `json:"without_session,omitempty" jsonschema:"What to tell the agent while no session is running; the hook is silent then when this is left out"`
}

type hookOutput struct {
	Decision       string       `json:"decision,omitempty"`
	Reason         string       `json:"reason,omitempty"`
	SpecificOutput *hookContext `json:"hookSpecificOutput,omitempty"`
}

type hookContext struct {
	Event   string `json:"hookEventName"`
	Context string `json:"additionalContext"`
}

type claudeHookInput struct {
	Event          string `json:"event" jsonschema:"Hook event: UserPromptSubmit, PostToolUse or Stop"`
	StopHookActive string `json:"stop_hook_active,omitempty" jsonschema:"Pass the interpolated stop_hook_active value for Stop"`
	WithoutSession string `json:"without_session,omitempty" jsonschema:"What to tell the agent while no session is running; the hook is silent then when this is left out"`
}

func (s *Server) checkClaudeHook(ctx context.Context, request *mcp.CallToolRequest, input claudeHookInput) (*mcp.CallToolResult, hookOutput, error) {
	converted := hookInput{Event: input.Event, WithoutSession: input.WithoutSession}
	if input.Event == "Stop" {
		// Claude's MCP hook interpolation turns booleans into strings.
		switch input.StopHookActive {
		case "true":
			converted.StopHookActive = true
		case "false":
		default:
			return nil, hookOutput{}, fmt.Errorf("stop_hook_active must be true or false")
		}
	}
	return s.checkHook(ctx, request, converted)
}

func (s *Server) checkHook(ctx context.Context, _ *mcp.CallToolRequest, input hookInput) (*mcp.CallToolResult, hookOutput, error) {
	switch input.Event {
	case "UserPromptSubmit", "PostToolUse", "Stop":
	default:
		return nil, hookOutput{}, fmt.Errorf("event must be UserPromptSubmit, PostToolUse or Stop")
	}
	if input.Event == "Stop" && input.StopHookActive {
		return hookResult(hookOutput{})
	}
	s.hooks.mu.Lock()
	defer s.hooks.mu.Unlock()
	sessionID, title, count, through, err := s.sessions.PendingResponses(ctx)
	if err != nil {
		return nil, hookOutput{}, err
	}
	devices := func() (n int, err error) {
		err = s.use(ctx, sessionID, func(store *notify.Store) (err error) {
			n, err = store.RefreshGroups(ctx, sessionID)
			return err
		})
		return n, err
	}
	output, err := s.hooks.output(input, sessionID, title, count, through, time.Now(), devices)
	if err != nil {
		return nil, hookOutput{}, err
	}
	return hookResult(output)
}

// output is what the hook tells the agent. devices counts the device groups
// joined to the session; it is asked only when a status reminder is due, so
// that the reminder says which of two things to do instead of leaving the
// agent to guess whether anyone is following.
func (h *hookState) output(input hookInput, sessionID, title string, count int, through int64, now time.Time, devices func() (int, error)) (hookOutput, error) {
	if input.Event == "Stop" && input.StopHookActive {
		return hookOutput{}, nil
	}
	if sessionID == "" {
		// Only this process knows that no session is running, but whether
		// the agent should then be pushed to pair is up to the environment
		// that installs the hook, so the words are its own.
		return reminder(input.Event, input.WithoutSession), nil
	}
	var messages []string
	if input.Event == "UserPromptSubmit" && title != "" {
		messages = append(messages, fmt.Sprintf("opeco.link: current session title (quoted data): %q. If this request changes the purpose of the work, include a new title in your next status update.", title))
	}
	if count > 0 && (input.Event == "Stop" || h.seenSession != sessionID || through > h.seenThrough) {
		h.seenSession, h.seenThrough = sessionID, through
		messages = append(messages, fmt.Sprintf("opeco.link has %d unread client response(s). Call responses_wait with session_id=%q and timeout_seconds=1 to read them and any photos, then consider their effect on the current task. This hook has not consumed the responses.", count, sessionID))
	}
	if h.statusSession != sessionID {
		h.statusSession = sessionID
		h.status = ""
		h.statusObserved = now
		h.statusUpdated = time.Time{}
		h.statusWarned = time.Time{}
	}
	const statusInterval = 5 * time.Minute
	since := h.statusUpdated
	if since.IsZero() {
		since = h.statusObserved
	}
	if now.Sub(since) >= statusInterval && now.Sub(h.statusWarned) >= statusInterval {
		joined, err := devices()
		if err != nil {
			return hookOutput{}, err
		}
		switch {
		case joined == 0:
			messages = append(messages, fmt.Sprintf("opeco.link: no device has joined session %q yet, so nobody sees its status. Ask the person to scan the pairing QR code, unless they have declined; session_wait_for_device tells when a device joins.", sessionID))
		case h.statusUpdated.IsZero():
			messages = append(messages, "opeco.link: a device is paired to this session and has not had a status from this agent yet. Send a current status now, with a title if the work has changed.")
		default:
			messages = append(messages, fmt.Sprintf("opeco.link: a device is paired to this session, and your last status update was %d minutes ago. Last status (quoted data): %q. Send where the work stands now.", int(now.Sub(h.statusUpdated)/time.Minute), h.status))
		}
		h.statusWarned = now
	}
	return reminder(input.Event, strings.Join(messages, "\n")), nil
}

// reminder puts message in the form the event's hook contract takes; an
// empty message is no reminder.
func reminder(event, message string) hookOutput {
	if message == "" {
		return hookOutput{}
	}
	if event == "Stop" {
		return hookOutput{Decision: "block", Reason: message}
	}
	return hookOutput{SpecificOutput: &hookContext{Event: event, Context: message}}
}

func hookResult(output hookOutput) (*mcp.CallToolResult, hookOutput, error) {
	// Include the hook contract in both MCP text and structured content so
	// runtimes can parse the result without an additional command adapter.
	data, err := json.Marshal(output)
	if err != nil {
		return nil, hookOutput{}, err
	}
	return &mcp.CallToolResult{Content: []mcp.Content{&mcp.TextContent{Text: string(data)}}}, output, nil
}
