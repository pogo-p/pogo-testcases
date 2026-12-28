package gosuite

import (
	"context"
	"errors"
	"fmt"
	"os"
	"path"
	"path/filepath"
	"slices"
	"strings"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

// Program is a case of this suite.
type Program struct {
	ID     string // gen/small/<topic>/<case> or gen/services/<name>
	Dir    string
	Module string // the folder of its go.mod
	Want   Want
	Topics []string
}

const (
	small    = "gen/small"
	services = "gen/services"
	feeder   = "publisher" // a service that only feeds the others
	lostWork = "lost-work" // the topic of what loses work
)

// Programs are all of them, in the repository at root.
func Programs(root string) ([]Program, error) {
	var out []Program
	var errs []error
	for _, pattern := range []string{small + "/*/*/main.go", services + "/*/main.go"} {
		files, _ := filepath.Glob(filepath.Join(root, filepath.FromSlash(pattern))) // the patterns are right
		for _, file := range files {
			dir := filepath.Dir(file)
			rel, err := filepath.Rel(root, dir)
			if err != nil {
				return nil, err
			}
			pr := Program{ID: filepath.ToSlash(rel), Dir: dir, Module: dir}
			if path.Base(pr.ID) == feeder {
				continue
			}
			if pr.Want, pr.Topics, err = read(file); err != nil {
				errs = append(errs, err)
				continue
			}
			about := "programs"
			if strings.HasPrefix(pr.ID, small) {
				about = path.Base(path.Dir(pr.ID))
				pr.Module = filepath.Join(root, filepath.FromSlash(small))
				errs = append(errs, pr.Want.named(path.Base(pr.ID)))
			}
			if pr.Want.Loses && about != lostWork {
				pr.Topics = append(pr.Topics, lostWork)
			}
			if !slices.Contains(pr.Topics, about) {
				pr.Topics = append([]string{about}, pr.Topics...)
			}
			out = append(out, pr)
		}
	}
	return out, errors.Join(errs...)
}

// Case is pr for the runner.
func (pr Program) Case() cases.Case { return cases.Case{ID: pr.ID, Topics: pr.Topics, Run: pr.run} }

// verdict is a line of pogo gen --format json.
type verdict struct {
	Test, Verdict, Msg string
	Last               []string
}

// run asks pogo gen, and then pogo check -x whether the model that gen wrote says the same.
func (pr Program) run(ctx context.Context, env cases.Env) cases.Result {
	if err := pr.copyTo(env.Dir); err != nil {
		return cases.Result{Got: "no copy", Outcome: cases.Broken, Why: err.Error()}
	}
	verdicts, none := cases.Lines[verdict](ctx, env, "gen", "--format", "json", "--set", "gen.memory=1000", ".")
	if none != nil {
		return *none
	}
	found := map[string]verdict{}
	for _, v := range verdicts {
		found[v.Test] = v
	}
	r := pr.Want.judge(found)
	if r.Outcome == cases.Broken {
		return r
	}
	tests, none := cases.Check(ctx, env, "-x", "--set", "check.workers=1", "--set", "check.search-memory=1000", "p")
	if none != nil {
		none.Got = "check: " + none.Got
		return *none
	}
	bug := func(v verdict) bool { return v.Verdict == "bug" || v.Verdict == "possible" || v.Verdict == "unknown" }
	checked := slices.ContainsFunc(tests, func(t cases.Test) bool { return t.Bug != nil })
	if checked != (bug(found[shutdown]) || bug(found[workers])) {
		return cases.Result{Got: "check differs", Outcome: cases.Wrong, Why: fmt.Sprintf("a bug by pogo check -x of the model: %t; pogo gen: %s", checked, r.Got)}
	}
	return r
}

// The questions gen answers: does the process end, and does main leave others at work?
const (
	shutdown = "Shutdown"
	workers  = "Workers"
)

// judge compares what gen found with w.
func (w Want) judge(found map[string]verdict) cases.Result {
	s, ok := found[shutdown]
	if !ok {
		return cases.Result{Got: "no verdict", Outcome: cases.Broken, Why: "gen says nothing of Shutdown"}
	}
	r := cases.Result{Got: s.Verdict, Why: strings.TrimSpace(s.Msg + " " + strings.Join(s.Last, "; "))}
	good := w.Ends == Exits
	switch s.Verdict {
	case "proven":
		if !good {
			r.Outcome = cases.Wrong
		}
	case "limited":
		if r.Outcome = cases.Open; !good {
			r.Outcome = cases.Wrong
		}
	case "bug":
		if good {
			r.Outcome = cases.Wrong
		}
	case "tested", "possible", "unknown":
		r.Outcome = cases.Open
	default:
		r.Outcome = cases.Broken
	}
	if r.Outcome != cases.Right || !good {
		return r
	}
	left, ok := found[workers]
	if !ok {
		left.Verdict = "proven" // no goroutine has work that main could leave
	}
	switch lost := left.Verdict == "bug" || left.Verdict == "possible"; {
	case w.Loses && !lost:
		return cases.Result{Got: "workers " + left.Verdict, Outcome: cases.Wrong, Why: "it loses work"}
	case !w.Loses && left.Verdict == "bug":
		return cases.Result{Got: "workers bug", Outcome: cases.Wrong, Why: left.Msg + " " + strings.Join(left.Last, "; ")}
	case !w.Loses && left.Verdict != "proven", w.Loses && left.Verdict == "possible":
		return cases.Result{Got: "workers " + left.Verdict, Outcome: cases.Open, Why: left.Msg}
	}
	return r
}

// copyTo copies the program and its module's files to dir, where it can be built and written beside.
func (pr Program) copyTo(dir string) error {
	if err := os.CopyFS(dir, os.DirFS(pr.Dir)); err != nil || pr.Module == pr.Dir {
		return err
	}
	for _, name := range []string{"go.mod", "go.sum"} {
		b, err := os.ReadFile(filepath.Join(pr.Module, name)) //nolint:gosec // a case
		if err != nil {
			return err
		}
		if err := os.WriteFile(filepath.Join(dir, name), b, 0o600); err != nil { //nolint:gosec // in the case's own folder
			return err
		}
	}
	return nil
}
