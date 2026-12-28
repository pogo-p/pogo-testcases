package gosuite

import (
	"slices"
	"testing"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

func TestParseWant(t *testing.T) {
	for s, ok := range map[string]bool{
		"exits": true, "exits, loses work": true, "hangs, rarely": true, "hangs, on TERM HUP": true, "crashes": true,
		"": false, "rarely": false, "exits, rarely": false, "hangs, loses work": false, "hangs, often": false,
	} {
		if _, err := parseWant(s); (err == nil) != ok {
			t.Errorf("%q: %v", s, err)
		}
	}
	if w, _ := parseWant("hangs, on TERM HUP"); !slices.Equal(w.Signals, []string{"TERM", "HUP"}) {
		t.Errorf("got %+v", w)
	}
}

func TestNamed(t *testing.T) {
	for _, c := range []struct {
		name string
		w    Want
		ok   bool
	}{
		{"ok_x", Want{Ends: Exits}, true}, {"bad_x", Want{Ends: Hangs}, true}, {"bad_x", Want{Ends: Exits, Loses: true}, true},
		{"ok_x", Want{Ends: Hangs}, false}, {"bad_x", Want{Ends: Exits}, false}, {"x", Want{Ends: Exits}, false},
	} {
		if err := c.w.named(c.name); (err == nil) != c.ok {
			t.Errorf("%s %+v: %v", c.name, c.w, err)
		}
	}
}

func TestUses(t *testing.T) {
	code := "import \"time\"\nvar mu sync.Mutex\nfunc f() { recover(); time.Sleep(1) }\n"
	if got := usesOf(code); !slices.Equal(got, []string{"locks", "panics"}) {
		t.Errorf("got %v", got)
	}
}

// TestJudge: a proof of what doesn't hold is wrong, whatever else is said.
func TestJudge(t *testing.T) {
	for _, c := range []struct {
		want     string
		shutdown string
		workers  string // "": gen doesn't say
		outcome  cases.Outcome
		got      string
	}{
		{"exits", "proven", "", cases.Right, "proven"},
		{"exits", "proven", "proven", cases.Right, "proven"},
		{"exits", "limited", "", cases.Open, "limited"},
		{"exits", "possible", "", cases.Open, "possible"},
		{"exits", "bug", "", cases.Wrong, "bug"},
		{"exits", "proven", "bug", cases.Wrong, "workers bug"},
		{"exits", "proven", "tested", cases.Open, "workers tested"},
		{"exits, loses work", "proven", "bug", cases.Right, "proven"},
		{"exits, loses work", "proven", "possible", cases.Open, "workers possible"},
		{"exits, loses work", "proven", "proven", cases.Wrong, "workers proven"},
		{"exits, loses work", "proven", "", cases.Wrong, "workers proven"},
		{"hangs", "bug", "proven", cases.Right, "bug"},
		{"hangs", "possible", "", cases.Open, "possible"},
		{"hangs", "proven", "bug", cases.Wrong, "proven"},
		{"hangs", "limited", "", cases.Wrong, "limited"},
		{"crashes", "tested", "", cases.Open, "tested"},
		{"exits", "new", "", cases.Broken, "new"},
	} {
		w, err := parseWant(c.want)
		if err != nil {
			t.Fatal(err)
		}
		found := map[string]verdict{shutdown: {Verdict: c.shutdown}}
		if c.workers != "" {
			found[workers] = verdict{Verdict: c.workers}
		}
		if r := w.judge(found); r.Outcome != c.outcome || r.Got != c.got {
			t.Errorf("%s, Shutdown %s, Workers %q: got %s %q, want %s %q", c.want, c.shutdown, c.workers, r.Outcome, r.Got, c.outcome, c.got)
		}
	}
	if r := (Want{Ends: Hangs}).judge(nil); r.Outcome != cases.Broken {
		t.Errorf("no verdict: %+v", r)
	}
}
