# Agent hooks

[Codex hooks](codex.json) and [Claude hooks](claude.json) check for new client
responses after tool calls and before ending a turn. The hook also reminds the
agent when its last status update is at least five minutes old, at most once
every five minutes, and says which of two things to do: with no device joined
to the session, to ask the person to pair; with one, to send a status. The
agent is not left to guess whether anyone follows the session. It does not
consume responses; the agent receives them through `responses_wait`. When the
user submits a prompt, the hook shows the current session title and asks the
agent to include a new title in its next `status` if the work has changed.

Install `opeco` using the [CLI installation instructions](../../README.md#install)
and configure it as described in [MCP server setup](../../README.md#mcp-server),
using the server name `opeco-link` and `args = ["mcp"]`.

Merge the `hooks` object from your agent's JSON file into its hook configuration,
preserving existing hooks. For Codex, follow [Codex hooks](https://learn.chatgpt.com/docs/hooks) and
review the configuration with `/hooks`. For Claude, merge it into
`.claude/settings.json` as described in [Claude hooks](https://code.claude.com/docs/en/hooks).

While no session is running the hooks say nothing. An environment that wants
its agents to pair without being asked, such as one where they are left to
work for hours, adds the words for that as `without_session` to the existing
`UserPromptSubmit` event so that they arrive while the person is there:

```json
"UserPromptSubmit": [
  {
    "hooks": [
      {
        "type": "mcp_tool",
        "server": "opeco-link",
        "tool": "claude_hook_check",
        "input": {
          "event": "UserPromptSubmit",
          "without_session": "No opeco.link session is running. Call session_create before you start."
        },
        "timeout": 3
      }
    ]
  }
]
```

For Codex the tool is `codex_hook_check`. The hook uses `without_session` only
while there is no active session.

Pair a client normally and send feedback while the agent is working. Hooks run
at lifecycle boundaries; they cannot immediately interrupt a running operation
or wake an idle agent. A Stop hook asks the agent to continue at most once.
