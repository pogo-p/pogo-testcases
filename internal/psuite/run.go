package psuite

import (
	"context"
	"fmt"
	"maps"
	"slices"
	"strings"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

// How much each search does. P's own runner stops a schedule after 1000 steps too.
var (
	random     = set("check.schedules=300", "check.max-steps=1000", "check.workers=2")
	exhaustive = append(set("check.schedules=2000", "check.max-steps=2000", "check.workers=2", "check.search-memory=1000"), "-x")
	tutorial   = set("check.schedules=300", "check.workers=2")
	proving    = set("verify.workers="+fmt.Sprint(solvers), "verify.timeout=10s", "verify.strategy=proof")
)

const solvers = 8 // at once, for each verify

func set(settings ...string) []string {
	var out []string
	for _, s := range settings {
		out = append(out, "--set", s)
	}
	return out
}

func (pr program) run(ctx context.Context, env cases.Env) cases.Result {
	switch pr.want {
	case rejected:
		a, none := env.Ask(ctx, append([]string{"check"}, pr.dirs...)...)
		if none != nil {
			return *none
		}
		return judgeRejected(a)
	case proof:
		r, none := cases.Verify(ctx, env, append(slices.Clone(proving), pr.dirs...)...)
		if none != nil {
			return *none
		}
		return judgeProofs(pr.fails, r)
	case "": // a tutorial
		tests, none := cases.Check(ctx, env, append(slices.Clone(tutorial), pr.dirs...)...)
		if none != nil {
			return *none
		}
		return judgeTests(pr.bugs, tests)
	}
	some, none := cases.Check(ctx, env, append(slices.Clone(random), pr.dirs...)...)
	if none != nil {
		return *none
	}
	if pr.tests != nil {
		if got := names(some, func(cases.Test) bool { return true }); !slices.Equal(got, pr.tests) {
			return cases.Result{Got: "other tests", Outcome: cases.Wrong, Why: strings.Join(got, " ")}
		}
	}
	all, none := cases.Check(ctx, env, append(slices.Clone(exhaustive), pr.dirs...)...)
	if none != nil {
		none.Got = "-x: " + none.Got
		return *none
	}
	return judge(pr.want == bug, some, all)
}

// judgeRejected: only a program with an error ends pogo that way, see its docs/config.md.
func judgeRejected(a cases.Answer) cases.Result {
	if a.Code != 3 {
		return cases.Result{Got: "accepted", Outcome: cases.Wrong, Why: fmt.Sprintf("exit %d %s", a.Code, a.Err)}
	}
	return cases.Result{Got: "rejected"}
}

// judge compares a random and an exhaustive search with whether the program has a bug.
func judge(hasBug bool, random, exhaustive []cases.Test) cases.Result {
	some, all := names(random, found), names(exhaustive, found)
	proven := len(names(exhaustive, func(t cases.Test) bool { return t.Proven })) == len(exhaustive)
	switch {
	case !hasBug && len(some)+len(all) > 0:
		return cases.Result{Got: "bug", Outcome: cases.Wrong, Why: message(append(random, exhaustive...))}
	case !hasBug:
		return cases.Result{Got: "no bug"}
	case proven:
		return cases.Result{Got: "proven", Outcome: cases.Wrong, Why: "pogo check -x"}
	case len(some) == 0 && len(all) == 0:
		return cases.Result{Got: "no bug", Outcome: cases.Open, Why: "neither search finds it"}
	case len(some) == 0:
		return cases.Result{Got: "no bug at random", Outcome: cases.Open, Why: "only pogo check -x finds it"}
	}
	return cases.Result{Got: "bug"}
}

// judgeTests compares which tests have a bug.
func judgeTests(want []string, tests []cases.Test) cases.Result {
	got := names(tests, found)
	for _, name := range got {
		if !slices.Contains(want, name) {
			return cases.Result{Got: "bug in " + name, Outcome: cases.Wrong, Why: message(tests)}
		}
	}
	for _, name := range want {
		if !slices.Contains(got, name) {
			return cases.Result{Got: "no bug in " + name, Outcome: cases.Open, Why: "the random search misses it"}
		}
	}
	return cases.Result{Got: "as known"}
}

// judgeProofs compares what pogo couldn't prove with what doesn't hold.
func judgeProofs(want []string, r cases.Proofs) cases.Result {
	got := map[string]bool{}
	for _, pr := range r.Proofs {
		for _, f := range pr.Failures {
			got[f.Step+": "+f.What] = true
		}
	}
	for _, what := range want {
		if !got[what] {
			return cases.Result{Got: "proved " + what, Outcome: cases.Wrong, Why: "it doesn't hold"}
		}
		delete(got, what)
	}
	if len(got) > 0 {
		return cases.Result{Got: fmt.Sprintf("%d not proved", len(got)), Outcome: cases.Open, Why: strings.Join(slices.Sorted(maps.Keys(got)), "; ")}
	}
	return cases.Result{Got: "as known"}
}

func found(t cases.Test) bool { return t.Bug != nil }

func names(tests []cases.Test, which func(cases.Test) bool) []string {
	var out []string
	for _, t := range tests {
		if which(t) {
			out = append(out, t.Test)
		}
	}
	return out
}

// message is what the first bug says.
func message(tests []cases.Test) string {
	if i := slices.IndexFunc(tests, found); i >= 0 {
		return tests[i].Bug.Msg
	}
	return ""
}
