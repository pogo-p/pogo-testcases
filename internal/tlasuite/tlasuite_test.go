package tlasuite

import (
	"encoding/json"
	"os"
	"path/filepath"
	"slices"
	"testing"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

// TestFolder: each model and proof module of a manifest is a proof of the translation, or a line says why not.
func TestFolder(t *testing.T) {
	const manifest = `{"modules": [
		{"path": "a/X.tla", "models": [{"path": "a/One.toolbox/MC.cfg", "result": "success"}, {"path": "a/Two-b.toolbox/MC.cfg", "result": "liveness failure"},
			{"path": "a/X.cfg", "result": "unknown"}]},
		{"path": "a/Y.tla", "models": [], "proof": {}}]}`
	const all = "Proof One_MC_cfg {\n}\nProof Two_b_MC_cfg {\n}\nProof Y_proof {\n}\nProof extra {\n}\n"
	for name, c := range map[string]struct {
		src string
		ok  bool
	}{
		"all":            {all + "Proof X_cfg {\n}\n", true},
		"one left out":   {all + "// X.cfg: not translated: why\n", true},
		"one forgotten":  {all, false},
		"one not listed": {all + "Proof X_cfg {\n}\nProof Z_cfg {\n}\n", false},
		"no such option": {"// verify: deep=3\n" + all + "Proof X_cfg {\n}\n", false},
	} {
		dir := t.TempDir()
		for file, text := range map[string]string{"manifest.json": manifest, "X.p": c.src} {
			if err := os.WriteFile(filepath.Join(dir, file), []byte(text), 0o600); err != nil {
				t.Fatal(err)
			}
		}
		got, err := folder(dir)
		if (err == nil) != c.ok || c.ok && len(got) != 1 {
			t.Errorf("%s: %d cases, %v", name, len(got), err)
		}
	}
	dir := t.TempDir()
	if err := os.WriteFile(filepath.Join(dir, "manifest.json"), []byte(manifest), 0o600); err != nil {
		t.Fatal(err)
	}
	got, err := results(dir)
	if err != nil || len(got) != 4 || got["One_MC.cfg"] != success || got["Two_b_MC.cfg"] != failure || got["X.cfg"] != unknown || got["Y.tla"] != success {
		t.Errorf("results: %v %v", got, err)
	}
}

// TestFolderStuck: a world with expect=liveness is the model of its name, if that fails upstream.
func TestFolderStuck(t *testing.T) {
	for result, ok := range map[string]bool{"liveness failure": true, "success": false} {
		dir := t.TempDir()
		if err := os.Mkdir(filepath.Join(dir, "PTst"), 0o700); err != nil {
			t.Fatal(err)
		}
		for file, text := range map[string]string{
			"manifest.json": `{"modules": [{"path": "a/X.tla", "models": [{"path": "a/X.cfg", "result": "` + result + `"}]}]}`,
			"X.p":           "Proof other {\n}\n", "PTst/X.p": "// check: exhaustive expect=liveness\n",
		} {
			if err := os.WriteFile(filepath.Join(dir, file), []byte(text), 0o600); err != nil {
				t.Fatal(err)
			}
		}
		if got, err := folder(dir); (err == nil) != ok || ok && len(got) != 2 {
			t.Errorf("%s: %d cases, %v", result, len(got), err)
		}
	}
}

func TestJudgeProofs(t *testing.T) {
	const (
		proved  = `{"proofs": [{"name": "P: l", "failures": []}]}`
		stuck   = `{"proofs": [{"name": "P: l", "failures": []}, {"name": "P: m", "failures": [{"what": "invariant i"}]}]}`
		traced  = `{"proofs": [{"name": "P: m", "failures": [{"what": "invariant i"}]}], "counterexamples": [{"what": "invariant i"}]}`
		between = `{"proofs": [{"name": "P: m", "failures": [{"what": "invariant i"}]}], "counterexamples": [{"what": "invariant i", "induction": "a step"}]}`
		premise = `{"proofs": [{"name": "P: l", "failures": []}], "unproven_premises": ["q"]}`
	)
	for _, c := range []struct {
		out, want string
		is        cases.Outcome
	}{
		{proved, success, cases.Right},
		{proved, unknown, cases.Right},
		{proved, failure, cases.Wrong},
		{traced, failure, cases.Right},
		{traced, unknown, cases.Right},
		{traced, success, cases.Wrong},
		{stuck, success, cases.Open},
		{stuck, failure, cases.Open},
		{stuck, unknown, cases.Open},
		{between, failure, cases.Open},
		{premise, success, cases.Open},
		{`{}`, success, cases.Broken},
	} {
		var r cases.Proofs
		if err := json.Unmarshal([]byte(c.out), &r); err != nil {
			t.Fatal(err)
		}
		if got := judge(map[string]string{"P": c.want}, r); got.Outcome != c.is {
			t.Errorf("%s, really %s: %+v, not %s", c.out, c.want, got, c.is)
		}
	}
}

func TestJudgeCheck(t *testing.T) {
	const (
		reaches = `{"test": "a", "activity": [{"machine": "M", "states": [{"state": "S", "entered": 1, "handlers": [
			{"events": ["e"], "does": "do", "ran": 1}, {"events": ["f"], "does": "do", "ran": 0}, {"events": ["g"], "does": "defer", "ran": 0}]}]},
			{"machine": "Mon", "states": [{"state": "T", "entered": 0}]}]}`
		other = `{"test": "b", "activity": [{"machine": "M", "states": [{"state": "S", "entered": 1, "handlers": [
			{"events": ["e"], "does": "do", "ran": 0}, {"events": ["f"], "does": "do", "ran": 2}]}]}]}`
	)
	c := check{monitors: []string{"Mon"}, unreached: []string{"M.S on f do"}}
	for _, k := range []struct {
		tests []string
		is    cases.Outcome
	}{
		{[]string{reaches}, cases.Right},
		{[]string{reaches, other}, cases.Open}, // together they reach f too
		{[]string{other}, cases.Open},
		{[]string{reaches, `{"test": "b", "bug": {"msg": "no"}}`}, cases.Wrong},
		{[]string{reaches, `{"test": "b", "outOfMemory": true}`}, cases.Open},
		{[]string{`{"test": "b", "unchecked": true}`}, cases.Open},
		{nil, cases.Broken},
	} {
		var tests []line
		for _, s := range k.tests {
			var l line
			if err := json.Unmarshal([]byte(s), &l); err != nil {
				t.Fatal(err)
			}
			tests = append(tests, l)
		}
		if got := c.judge(tests); got.Outcome != k.is {
			t.Errorf("%q: %+v, not %s", k.tests, got, k.is)
		}
	}
}

// TestJudgeStuck: with expect=liveness every test needs a liveness bug, and no other.
func TestJudgeStuck(t *testing.T) {
	const lasso = `{"test": "a", "bug": {"msg": "liveness: S can loop forever through hot states (now H) without a cold one"}}`
	for _, k := range []struct {
		tests []string
		is    cases.Outcome
	}{
		{[]string{lasso}, cases.Right},
		{[]string{lasso, `{"test": "b"}`}, cases.Wrong},
		{[]string{`{"test": "b", "bug": {"msg": "assertion failed"}}`}, cases.Wrong},
		{[]string{`{"test": "b", "bug": {"msg": "liveness: S spent 20 steps in hot states (now H) without reaching a cold one"}}`}, cases.Wrong},
		{[]string{`{"test": "b", "outOfMemory": true}`}, cases.Open},
	} {
		tests := make([]line, len(k.tests))
		for i, s := range k.tests {
			if err := json.Unmarshal([]byte(s), &tests[i]); err != nil {
				t.Fatal(err)
			}
		}
		if got := (check{stuck: true}).judge(tests); got.Outcome != k.is {
			t.Errorf("%q: %+v, not %s", k.tests, got, k.is)
		}
	}
}

func TestSettings(t *testing.T) {
	got, err := checkSettings("// check: exhaustive ints=0..2\n")
	if err != nil || !slices.Contains(got, "check.exhaustive=true") || !slices.Contains(got, "check.pure-ints=0..2") ||
		slices.Contains(got, "check.schedules=300") {
		t.Errorf("%q %v", got, err)
	}
	if got, err = verifySettings("// verify: timeout=9\n"); err != nil || !slices.Contains(got, "verify.timeout=9s") {
		t.Errorf("%q %v", got, err)
	}
}
