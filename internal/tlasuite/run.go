package tlasuite

import (
	"context"
	"fmt"
	"maps"
	"regexp"
	"slices"
	"strings"
	"time"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

const (
	solvers = 8                // at once, for each verify
	limit   = 30 * time.Minute // for the longest proof
)

// The results of a proof, in the manifests' words.
const (
	success = "success"
	failure = "safety failure" // with a trace from the initial states
	unknown = "unknown"        // TLC didn't finish: pogo must decide
	open    = "not proved"     // and no trace either
)

var (
	checkLine  = regexp.MustCompile(`(?m)^// check: (.*)$`)
	verifyLine = regexp.MustCompile(`(?m)^// verify: (.*)$`)
)

// checkSettings are pogo's for a world: a line "// check: schedules=N max-steps=N worlds=N ints=LO..HI exhaustive pct=N pos"
// in it changes them. expect=liveness, there too, is for judge.
func checkSettings(src string) ([]string, error) {
	set := map[string]string{"schedules": "300", "max-steps": "1000", "workers": "2", "worlds": "0", "search-memory": "2048"}
	return settings("check", checkLine, src, set, func(k, v string) bool {
		switch k {
		case "schedules", "max-steps", "worlds", "pct":
			set[k] = v
		case "ints":
			set["pure-ints"] = v
		case "exhaustive":
			delete(set, "schedules")
			set[k] = "true"
		case "pos":
			set[k] = "true"
		case "expect":
			return v == "liveness"
		default:
			return false
		}
		return true
	})
}

// verifySettings are pogo's for a file's proofs. One machine and 7 steps find most of TLC's failures; a line "// verify:
// depth=N machines=M explore=STATES explore-timeout=S timeout=S search-timeout=S unroll=U strategy=search" asks for more.
func verifySettings(src string) ([]string, error) {
	set := map[string]string{"workers": fmt.Sprint(solvers), "machines": "1", "depth": "7", "explore": "100000", "explore-timeout": "0s",
		"deterministic": "true", // others run beside it: the clock would change slow verdicts
		"search-memory": "2048", "solver-memory": "8192"}
	return settings("verify", verifyLine, src, set, func(k, v string) bool {
		switch k {
		case "depth", "machines", "explore", "unroll", "strategy":
			set[k] = v
		case "timeout", "search-timeout", "explore-timeout":
			set[k] = v + "s"
		default:
			return false
		}
		return true
	})
}

// settings are the arguments for set, once change was given each key=value of the line in src.
func settings(command string, line *regexp.Regexp, src string, set map[string]string, change func(k, v string) bool) ([]string, error) {
	if m := line.FindStringSubmatch(src); m != nil {
		for kv := range strings.FieldsSeq(m[1]) {
			if k, v, _ := strings.Cut(kv, "="); !change(k, v) {
				return nil, fmt.Errorf("%s: what is %s?", m[0], kv)
			}
		}
	}
	var out []string
	for _, k := range slices.Sorted(maps.Keys(set)) {
		out = append(out, "--set", command+"."+k+"="+set[k])
	}
	return out, nil
}

// proofs are those of a file.
type proofs struct {
	file string
	set  []string
	want map[string]string // the result of each
}

func (pr proofs) run(ctx context.Context, env cases.Env) cases.Result {
	env.Limit = limit
	r, none := cases.Verify(ctx, env, append(slices.Clone(pr.set), pr.file)...)
	if none != nil {
		return *none
	}
	return judge(pr.want, r)
}

// judge compares each proof's result with what is true, and says the worst.
func judge(want map[string]string, r cases.Proofs) cases.Result {
	got := outcomes(r)
	said := map[cases.Outcome][]string{}
	for _, name := range slices.Sorted(maps.Keys(want)) {
		g, w := got[name], want[name]
		switch {
		case g == "":
			said[cases.Broken] = append(said[cases.Broken], "nothing of "+name)
		case g == open:
			said[cases.Open] = append(said[cases.Open], "not proved: "+name)
		case g == w || w == unknown:
		case g == success:
			said[cases.Wrong] = append(said[cases.Wrong], "proved: "+name)
		default:
			said[cases.Wrong] = append(said[cases.Wrong], "refuted: "+name)
		}
	}
	if len(r.Unproven) > 0 {
		said[cases.Open] = append(said[cases.Open], "premises not proved: "+strings.Join(r.Unproven, " "))
	}
	for _, o := range []cases.Outcome{cases.Broken, cases.Wrong, cases.Open} {
		if len(said[o]) > 0 {
			return cases.Result{Got: strings.Join(said[o], ", "), Outcome: o}
		}
	}
	return cases.Result{Got: "as upstream"}
}

// outcomes are the results of the proof blocks.
func outcomes(r cases.Proofs) map[string]string {
	traced := map[string]bool{}
	for _, c := range r.Counterexamples {
		if c.Induction == "" {
			traced[c.What] = true
		}
	}
	out := map[string]string{}
	for _, pr := range r.Proofs {
		name, _, _ := strings.Cut(pr.Name, ": ")
		switch {
		case slices.ContainsFunc(pr.Failures, func(f cases.Unproved) bool { return traced[f.What] }):
			out[name] = failure
		case len(pr.Failures) > 0 && out[name] != failure:
			out[name] = open
		case out[name] == "":
			out[name] = success
		}
	}
	return out
}

// check is a translation in its test world: no test has a bug, and together they reach every state and handler, so the
// proof isn't about a program that never gets going.
type check struct {
	files     []string
	set       []string
	unreached []string // the exceptions, sorted
	monitors  []string // what a spec machine doesn't reach is no matter
	stuck     bool     // instead, each test has a cycle that breaks its liveness, where its search ends
}

// line is one of check --format json --coverage.
type line struct {
	cases.Test
	OutOfMemory bool
	Unchecked   bool
	Activity    []struct {
		Machine string
		States  []struct {
			State    string
			Entered  int
			Handlers []struct {
				Events []string
				Does   string
				Ran    int
			}
		}
		Receives []struct {
			At     string
			Events []string
			Ran    int
		}
	}
}

func (c check) run(ctx context.Context, env cases.Env) cases.Result {
	env.Limit = limit
	args := append([]string{"check", "--format", "json", "--coverage"}, c.set...)
	tests, none := cases.Lines[line](ctx, env, append(args, c.files...)...)
	if none != nil {
		return *none
	}
	return c.judge(tests)
}

func (c check) judge(tests []line) cases.Result {
	if len(tests) == 0 {
		return cases.Result{Got: "no tests", Outcome: cases.Broken}
	}
	for _, t := range tests {
		switch {
		case t.Bug != nil && c.stuck && strings.Contains(t.Bug.Msg, " can loop forever through hot states "): // not a run cut short
		case t.Bug != nil:
			return cases.Result{Got: "bug in " + t.Test.Test, Outcome: cases.Wrong, Why: t.Bug.Msg}
		case t.OutOfMemory:
			return cases.Result{Got: "out of memory", Outcome: cases.Open, Why: t.Test.Test + " isn't all checked"}
		case t.Unchecked:
			return cases.Result{Got: "unchecked", Outcome: cases.Open, Why: "no schedule of " + t.Test.Test + " ran to its end"}
		case c.stuck:
			return cases.Result{Got: "no bug in " + t.Test.Test, Outcome: cases.Wrong, Why: "upstream's model fails its liveness"}
		}
	}
	if c.stuck {
		return cases.Result{Got: "as upstream"}
	}
	if never := c.never(tests); !slices.Equal(never, c.unreached) {
		return cases.Result{Got: "reaches other handlers", Outcome: cases.Open, Why: fmt.Sprintf("never reached %q, its lines say %q", never, c.unreached)}
	}
	return cases.Result{Got: "no bug"}
}

// never is what no test reached of the machines it created, sorted.
func (c check) never(tests []line) []string {
	ran, missed := map[string]int{}, map[[2]string]int{} // tests that created a machine; that missed something of it
	for _, t := range tests {
		for _, a := range t.Activity {
			if slices.Contains(c.monitors, a.Machine) {
				continue
			}
			ran[a.Machine]++
			miss := func(what string) { missed[[2]string{a.Machine, what}]++ }
			for _, s := range a.States {
				if s.Entered == 0 {
					miss("." + s.State)
				}
				for _, h := range s.Handlers {
					if h.Ran == 0 && h.Does != "defer" && h.Does != "ignore" {
						miss("." + s.State + " on " + strings.Join(h.Events, ", ") + " " + h.Does)
					}
				}
			}
			for _, r := range a.Receives {
				if r.Ran == 0 {
					miss(" receive at " + r.At + " case " + strings.Join(r.Events, ", "))
				}
			}
		}
	}
	var out []string
	for m, n := range missed {
		if n == ran[m[0]] {
			out = append(out, m[0]+m[1])
		}
	}
	slices.Sort(out)
	return out
}
