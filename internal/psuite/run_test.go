package psuite

import (
	"encoding/json"
	"testing"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

func test(name string, bug, proven bool) cases.Test {
	t := cases.Test{Test: name, Proven: proven}
	if bug {
		t.Bug = &struct{ Msg string }{"boom"}
	}
	return t
}

func TestJudge(t *testing.T) {
	bug, none, proof := test("t", true, false), test("t", false, false), test("t", false, true)
	for _, c := range []struct {
		name      string
		hasBug    bool
		some, all []cases.Test
		outcome   cases.Outcome
	}{
		{"clean", false, []cases.Test{none}, []cases.Test{proof}, cases.Right},
		{"clean, search unfinished", false, []cases.Test{none}, []cases.Test{none}, cases.Right},
		{"clean, bug at random", false, []cases.Test{bug}, []cases.Test{proof}, cases.Wrong},
		{"clean, bug by -x", false, []cases.Test{none}, []cases.Test{bug}, cases.Wrong},
		{"bug by both", true, []cases.Test{bug}, []cases.Test{bug}, cases.Right},
		{"bug, search unfinished", true, []cases.Test{bug}, []cases.Test{none}, cases.Right},
		{"bug, but proven", true, []cases.Test{bug}, []cases.Test{proof}, cases.Wrong},
		{"bug in one of two", true, []cases.Test{none, bug}, []cases.Test{proof, bug}, cases.Right},
		{"bug by -x only", true, []cases.Test{none}, []cases.Test{bug}, cases.Open},
		{"bug by none", true, []cases.Test{none}, []cases.Test{none}, cases.Open},
	} {
		if r := judge(c.hasBug, c.some, c.all); r.Outcome != c.outcome {
			t.Errorf("%s: got %s %q, want %s", c.name, r.Outcome, r.Got, c.outcome)
		}
	}
}

func TestJudgeTests(t *testing.T) {
	tests := []cases.Test{test("a", true, false), test("b", false, false)}
	for _, c := range []struct {
		want    []string
		outcome cases.Outcome
	}{{[]string{"a"}, cases.Right}, {nil, cases.Wrong}, {[]string{"a", "b"}, cases.Open}, {[]string{"b"}, cases.Wrong}} {
		if r := judgeTests(c.want, tests); r.Outcome != c.outcome {
			t.Errorf("%v: got %s %q, want %s", c.want, r.Outcome, r.Got, c.outcome)
		}
	}
}

func TestJudgeProofs(t *testing.T) {
	var r cases.Proofs
	if err := json.Unmarshal([]byte(`{"proofs": [{"failures": [{"step": "a", "what": "x"}]}, {"failures": [{"step": "b", "what": "y"}]}]}`), &r); err != nil {
		t.Fatal(err)
	}
	for _, c := range []struct {
		fails   []string // what doesn't hold
		outcome cases.Outcome
	}{{[]string{"a: x", "b: y"}, cases.Right}, {[]string{"a: x"}, cases.Open}, {[]string{"a: x", "b: y", "c: z"}, cases.Wrong}, {nil, cases.Open}} {
		if got := judgeProofs(c.fails, r); got.Outcome != c.outcome {
			t.Errorf("%q: got %s %q, want %s", c.fails, got.Outcome, got.Got, c.outcome)
		}
	}
}

func TestJudgeRejected(t *testing.T) {
	for code, want := range map[int]cases.Outcome{0: cases.Wrong, 1: cases.Wrong, 2: cases.Wrong, 3: cases.Right, 4: cases.Wrong} {
		if r := judgeRejected(cases.Answer{Code: code}); r.Outcome != want {
			t.Errorf("exit %d: got %s, want %s", code, r.Outcome, want)
		}
	}
}
