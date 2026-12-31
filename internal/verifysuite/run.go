package verifysuite

import (
	"cmp"
	"context"
	"fmt"
	"slices"
	"strconv"
	"strings"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

// common is for every run: a world of one machine, and times that only an endless search reaches.
var common = []string{"workers=2", "machines=1", "depth=4", "timeout=5s", "search-timeout=10s", "explore-timeout=5s"}

// ways are how pogo verify can settle a program. Each must say the same.
var ways = []struct {
	name   string
	set    []string
	proves bool // it tries a proof
}{
	{"proof and search", nil, true},
	{"explicit search", []string{"strategy=search"}, false},
	{"solver's search", []string{"strategy=search", "explore=0"}, false},
}

const asItSays = "as it says"

func (pr program) run(ctx context.Context, env cases.Env) cases.Result {
	worst := cases.Result{Got: asItSays}
	for _, way := range ways {
		var args []string
		for _, kv := range slices.Concat(common, way.set) {
			args = append(args, "--set", "verify."+kv)
		}
		said, none := cases.Verify(ctx, env, slices.Concat(args, pr.set, []string{pr.file})...)
		var r cases.Result
		if none != nil {
			r = *none
		} else {
			r = pr.judge(said, way.proves)
		}
		if r.Outcome > worst.Outcome {
			worst = r
			worst.Got = way.name + ": " + r.Got
		}
	}
	return worst
}

// judge compares what pogo couldn't prove, if it tried, and what it has a trace to, with what the program says.
func (pr program) judge(said cases.Proofs, proves bool) cases.Result {
	traced, unsure, unshown := map[string]bool{}, map[string]bool{}, map[string]bool{}
	for _, c := range said.Counterexamples {
		switch at := place(c.What, c.At.Line); {
		case c.Induction != "": // from a state that may not be reachable
		case c.Explicit || c.Replayed && c.Broken:
			traced[at] = true
		default:
			unsure[at] = true
		}
	}
	for _, p := range said.Proofs {
		for _, f := range p.Failures {
			unshown[place(f.What, lineOf(f.At))] = true
		}
	}
	var wrong, open []string
	for at := range traced {
		if m := pr.marks[at]; m != fails && m != endless {
			wrong = append(wrong, "a trace to "+at)
		}
	}
	for at := range unsure {
		if !traced[at] {
			open = append(open, "an unconfirmed trace to "+at)
		}
	}
	for _, at := range pr.at(fails) {
		switch {
		case proves && !unshown[at]:
			wrong = append(wrong, "proved "+at)
		case !traced[at] && said.Exhausted:
			wrong = append(wrong, "no state fails "+at)
		case !traced[at] && !unsure[at]:
			open = append(open, "no trace to "+at)
		}
	}
	for at := range unshown {
		if proves && pr.marks[at] == "" {
			open = append(open, "not proved: "+at)
		}
	}
	for outcome, what := range map[cases.Outcome][]string{cases.Wrong: wrong, cases.Open: open} {
		if slices.Sort(what); len(what) > 0 && (outcome == cases.Wrong || len(wrong) == 0) {
			return cases.Result{Got: what[0], Outcome: outcome, Why: strings.Join(what, "; ")}
		}
	}
	return cases.Result{Got: asItSays}
}

// lineOf is the line of a file:line:column.
func lineOf(at string) int {
	parts := strings.Split(at, ":")
	n, err := strconv.Atoi(cmp.Or(parts[max(0, len(parts)-2)], "0"))
	if err != nil {
		panic(fmt.Sprintf("no line in pogo's place %q", at))
	}
	return n
}
