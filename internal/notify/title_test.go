package notify

import "testing"

func TestPrefixTitle(t *testing.T) {
	for _, c := range []struct{ prefix, title, want string }{
		{"", "Work", "Work"},
		{"vm: ", "Work", "vm: Work"},
		{"vm: ", "vm: Work", "vm: Work"},
		{"vm: ", "vm", "vm: vm"},
	} {
		if got := PrefixTitle(c.prefix, c.title); got != c.want {
			t.Errorf("PrefixTitle(%q, %q) = %q, want %q", c.prefix, c.title, got, c.want)
		}
	}
}
