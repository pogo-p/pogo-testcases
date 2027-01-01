package checksuite

import (
	"os"
	"path/filepath"
	"strings"
	"testing"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

func TestRead(t *testing.T) {
	pr, err := read("// Words.\n// rare\n// check: max-steps=5 pct=2\n// want: a: BUG x: y\n// says: a: M(1) halts\n// want: b: proven\n// want: c: within limits\n// want: d: tested\n")
	if err != nil {
		t.Fatal(err)
	}
	a := pr.wants["a"]
	if !pr.rare || strings.Join(pr.set, " ") != "max-steps=5 pct=2" || a.verdict != bug || a.msg != "x: y" || a.says[0] != "M(1) halts" {
		t.Errorf("read %+v", pr)
	}
	if pr.wants["b"].verdict != proven || pr.wants["c"].verdict != within || pr.wants["d"].verdict != tested {
		t.Errorf("read %+v", pr.wants)
	}
	for _, src := range []string{
		"", "// want: a: perhaps\n", "// want: a: BUG\n", "// want: a: proven for ever\n", "// says: a: x\n",
		"// want: a: proven\n// want: a: proven\n", "// want: a: proven\n// refused: x\n",
	} {
		if pr, err := read(src); err == nil {
			t.Errorf("%q reads as %+v", src, pr)
		}
	}
}

func TestNames(t *testing.T) {
	for name, right := range map[string]bool{"ok_a.p": false, "bad_a.p": true, "a.p": false} {
		root := t.TempDir()
		dir := filepath.Join(root, "check", "small", "order")
		if err := os.MkdirAll(dir, 0o700); err != nil {
			t.Fatal(err)
		}
		if err := os.WriteFile(filepath.Join(dir, name), []byte("// want: a: BUG x\n"), 0o600); err != nil {
			t.Fatal(err)
		}
		if _, err := Cases(root); (err == nil) != right {
			t.Errorf("%s: %v", name, err)
		}
	}
}

func TestJudge(t *testing.T) {
	const (
		found  = "BUG  a: f.p:1:2: assertion failed: x\n     exhaustive search after 1 schedules\n       M(1) halts\n"
		clean  = "ok   a: no bug in 1 states, 1 schedules (0s); proven: every schedule explored to its end\n"
		limits = "ok   a: no bug in 1 states, 1 schedules (0s); proven within limits: every schedule\n"
		cut    = "ok   a: no bug in 1 states, 1 schedules (0s); tested, not proven: 1 schedules cut at check.max-steps\n"
		some   = "ok   a: 1000 schedules, no bug (1ms)\n"
	)
	exact, random := way{}, way{random: true}
	for _, c := range []struct {
		src, out string
		code     int
		by       way
		want     cases.Outcome
	}{
		{"// want: a: BUG x", found, 1, exact, cases.Right},
		{"// want: a: BUG x\n// says: a: M(1) halts", found, 1, exact, cases.Right},
		{"// want: a: BUG x\n// says: a: M(2) halts", found, 1, exact, cases.Wrong},
		{"// want: a: BUG x\n// says: a: M(2) halts", found, 1, random, cases.Right},
		{"// want: a: BUG y", found, 1, exact, cases.Wrong},
		{"// want: a: BUG x", clean, 0, exact, cases.Wrong},
		{"// want: a: BUG x", cut, 0, exact, cases.Open},
		{"// want: a: BUG x", some, 0, random, cases.Open},
		{"// rare\n// want: a: BUG x", some, 0, random, cases.Right},
		{"// want: a: proven", clean, 0, exact, cases.Right},
		{"// want: a: proven", some, 0, random, cases.Right},
		{"// want: a: proven", found, 1, random, cases.Wrong},
		{"// want: a: proven", limits, 0, exact, cases.Wrong},
		{"// want: a: proven", cut, 0, exact, cases.Open},
		{"// want: a: within limits", limits, 0, exact, cases.Right},
		{"// want: a: within limits", clean, 0, exact, cases.Wrong},
		{"// want: a: tested", cut, 0, exact, cases.Right},
		{"// want: a: tested", clean, 0, exact, cases.Wrong},
		{"// want: a: proven\n// want: b: proven", clean, 0, exact, cases.Wrong},
		{"// want: a: proven", "FAIL a: stopped before one schedule ended\n", 1, exact, cases.Broken},
		{"// want: a: proven", "", 3, exact, cases.Broken},
		{"// refused: no", "", 0, exact, cases.Wrong},
	} {
		pr, err := read(c.src + "\n")
		if err != nil {
			t.Fatal(err)
		}
		if r := pr.judge(cases.Answer{Out: []byte(c.out), Code: c.code}, c.by, t.TempDir()); r.Outcome != c.want {
			t.Errorf("%s with %q: %v (%s), want %v", c.src, c.out, r.Outcome, r.Got, c.want)
		}
	}
	pr, err := read("// refused: no such\n")
	if r := pr.judge(cases.Answer{Err: "pogo: no such thing", Code: 3}, exact, ""); err != nil || r.Outcome != cases.Right {
		t.Errorf("refused: %v, %v", r, err)
	}
}
