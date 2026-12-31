package verifysuite

import (
	"encoding/json"
	"fmt"
	"os"
	"path/filepath"
	"slices"
	"strings"
	"testing"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

func TestRead(t *testing.T) {
	pr := read("// verify: machines=2 depth=3\nassert a; // fails\ninvariant i: b; // fails\nassert c; // unproved\nwhile (true) { } // endless\nassert d; // it fails\n")
	want := map[string]mark{"line 2": fails, "invariant i": fails, "line 4": unproved, "line 5": endless}
	if fmt.Sprint(pr.marks) != fmt.Sprint(want) {
		t.Errorf("marks %v, want %v", pr.marks, want)
	}
	if want := []string{"--set", "verify.machines=2", "--set", "verify.depth=3"}; !slices.Equal(pr.set, want) {
		t.Errorf("settings %v, want %v", pr.set, want)
	}
}

func TestNames(t *testing.T) {
	for name, right := range map[string]bool{"ok_a.p": false, "bad_a.p": true, "a.p": false} {
		root := t.TempDir()
		dir := filepath.Join(root, "verify", "small", "loops")
		if err := os.MkdirAll(dir, 0o700); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dir, name), []byte("assert false; // fails\n"), 0o600); err != nil {
			t.Fatal(err)
		}
		if _, err := Cases(root); (err == nil) != right {
			t.Errorf("%s: %v", name, err)
		}
	}
}

func TestJudge(t *testing.T) {
	const (
		failing = "assert a; // fails"
		holding = "assert a;"
		traced  = `{"What": "assertion", "At": {"Line": 1}, "Replayed": true, "Broken": true}`
		unsure  = `{"What": "assertion", "At": {"Line": 1}, "Broken": true}`
		induct  = `{"What": "assertion", "At": {"Line": 1}, "Induction": "x"}`
		unshown = `"proofs": [{"failures": [{"at": "a.p:1:7", "what": "assertion"}]}]`
	)
	for _, c := range []struct {
		name, src string
		proves    bool
		said      string
		outcome   cases.Outcome
	}{
		{"holds, proved", holding, true, ``, cases.Right},
		{"holds, not proved", holding, true, unshown, cases.Open},
		{"holds, not proved, as marked", holding + " // unproved", true, unshown, cases.Right},
		{"holds, not proved by a search", holding, false, unshown, cases.Right},
		{"holds, a trace", holding, false, `"counterexamples": [` + traced + `]`, cases.Wrong},
		{"holds, an unconfirmed trace", holding, false, `"counterexamples": [` + unsure + `]`, cases.Open},
		{"holds, a trace from any state", holding, false, `"counterexamples": [` + induct + `]`, cases.Right},
		{"fails, a trace", failing, false, `"counterexamples": [` + traced + `]`, cases.Right},
		{"fails, a trace and not proved", failing, true, unshown + `, "counterexamples": [` + traced + `]`, cases.Right},
		{"fails, a trace, but proved", failing, true, `"counterexamples": [` + traced + `]`, cases.Wrong},
		{"fails, no trace", failing, false, ``, cases.Open},
		{"fails, no trace in all states", failing, false, `"exhausted": true`, cases.Wrong},
		{"fails, an unconfirmed trace", failing, false, `"counterexamples": [` + unsure + `]`, cases.Open},
		{"ends or not, a trace", "while (true) { } // endless", false, `"counterexamples": [` + traced + `]`, cases.Right},
		{"ends or not, no trace", "while (true) { } // endless", false, ``, cases.Right},
	} {
		var said cases.Proofs
		if err := json.Unmarshal([]byte("{"+strings.TrimPrefix(c.said, ",")+"}"), &said); err != nil {
			t.Fatal(c.name, err)
		}
		if r := read(c.src).judge(said, c.proves); r.Outcome != c.outcome {
			t.Errorf("%s: %s %q, want %s", c.name, r.Outcome, r.Got, c.outcome)
		}
	}
}
