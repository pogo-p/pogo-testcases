package checksuite

import (
	"context"
	"fmt"
	"maps"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

// way is one way to go through a program's schedules.
type way struct {
	name   string
	set    []string // settings of check
	random bool     // it proves nothing
	misses bool     // nor need it find every bug
}

var ways = []way{
	{name: "-x", set: []string{"exhaustive=true", "coverage=true", "workers=2"}},
	{name: "-x, one worker", set: []string{"exhaustive=true", "coverage=true", "workers=1"}},
	{name: "random", set: []string{"workers=2"}, random: true},
	{name: "pct", set: []string{"workers=2", "pct=3"}, random: true, misses: true},
}

func (pr program) run(ctx context.Context, env cases.Env) cases.Result {
	worst := cases.Result{Got: cases.AsItSays}
	for _, way := range ways {
		args := []string{"check", pr.file}
		for _, kv := range slices.Concat(way.set, pr.set) {
			args = append(args, "--set", "check."+kv)
		}
		a, none := env.Ask(ctx, args...)
		var r cases.Result
		if none != nil {
			r = *none
		} else {
			r = pr.judge(a, way, env.Dir)
		}
		worst = cases.Worse(worst, r, way.name+": ")
	}
	return worst
}

// judge compares what pogo printed, and the traces it wrote below dir, with what the program says.
func (pr program) judge(a cases.Answer, by way, dir string) cases.Result {
	if pr.refused != "" {
		if a.Code != 3 || !strings.Contains(a.Err, pr.refused) {
			return cases.Result{Got: "not refused", Outcome: cases.Wrong, Why: fmt.Sprintf("exit %d, %s", a.Code, a.Err)}
		}
		return cases.Result{Got: cases.AsItSays}
	}
	if a.Code > 1 {
		return cases.Result{Got: fmt.Sprintf("exit %d", a.Code), Outcome: cases.Broken, Why: a.Err}
	}
	said := answers(string(a.Out))
	if got, want := slices.Sorted(maps.Keys(said)), slices.Sorted(maps.Keys(pr.wants)); !slices.Equal(got, want) {
		return cases.Result{Got: "other tests", Outcome: cases.Wrong, Why: strings.Join(got, " ")}
	}
	by.misses = by.misses || pr.rare
	worst := cases.Result{Got: cases.AsItSays}
	for _, test := range slices.Sorted(maps.Keys(said)) {
		trace, err := os.ReadFile(filepath.Join(dir, "pogo-out", "trace-"+test+".txt")) //nolint:gosec // pogo's own
		if err != nil && !os.IsNotExist(err) {
			return cases.Result{Got: "no trace", Outcome: cases.Broken, Why: err.Error()}
		}
		worst = cases.Worse(worst, pr.wants[test].judge(said[test], string(trace), by), test+" ")
	}
	return worst
}

// answer starts what pogo check says about a test.
var answer = regexp.MustCompile(`(?m)^(?:BUG |FAIL|ok  ) (\w+): `)

// answers are what pogo printed about each test, from its first line to the next test's.
func answers(out string) map[string]string {
	said, at := map[string]string{}, answer.FindAllStringSubmatchIndex(out, -1)
	for i, m := range at {
		end := len(out)
		if i+1 < len(at) {
			end = at[i+1][0]
		}
		said[out[m[2]:m[3]]] = out[m[0]:end]
	}
	return said
}

func (w want) judge(said, trace string, by way) cases.Result {
	first, _, _ := strings.Cut(said, "\n")
	got := verdictOf(first)
	if by.random && got != bug {
		if w.verdict == bug && !by.misses {
			return cases.Result{Got: "no bug", Outcome: cases.Open, Why: first}
		}
		return cases.Result{}
	}
	switch got {
	case "":
		return cases.Result{Got: "no verdict", Outcome: cases.Broken, Why: first}
	case w.verdict:
	case tested: // it gave up
		return cases.Result{Got: string(got), Outcome: cases.Open, Why: first}
	default:
		return cases.Result{Got: string(got), Outcome: cases.Wrong, Why: first}
	}
	if !strings.Contains(first, w.msg) {
		return cases.Result{Got: "another bug", Outcome: cases.Wrong, Why: first}
	}
	for _, text := range w.says {
		if !by.random && !strings.Contains(said+trace, text) {
			return cases.Result{Got: "doesn't say " + text, Outcome: cases.Wrong, Why: said + trace}
		}
	}
	return cases.Result{}
}

// verdictOf reads the first line of what pogo says about a test.
func verdictOf(first string) verdict {
	switch {
	case strings.HasPrefix(first, "BUG "):
		return bug
	case strings.HasPrefix(first, "FAIL"):
		return ""
	case strings.Contains(first, "; proven within limits"):
		return within
	case strings.Contains(first, "; proven: "):
		return proven
	}
	return tested
}
