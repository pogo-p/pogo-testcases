// Package psuite is the suite of `pogo check` on P's own programs, in p/: its regression tests and its tutorials.
package psuite

import (
	"fmt"
	"io/fs"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

const (
	regressions = "p/RegressionTests"
	tutorials   = "p/Tutorial"
)

// What P's folders say of the programs in them.
const (
	clean    = "Correct"
	bug      = "DynamicError"
	rejected = "StaticError"
	proof    = "proof" // not a folder of P's: a tutorial for pogo verify
)

// program is a case of this suite.
type program struct {
	id    string
	about string   // its first topic
	dirs  []string // what pogo reads
	want  string
	tests []string // the names of its tests, if P lists them
	bugs  []string // a tutorial's tests that have a bug
	fails []string // what doesn't hold of a tutorial's proofs, each "step: what"
}

// features are the topics of P's folders of regression tests.
var features = map[string]string{
	"Feature1SMLevelDecls": "states",
	"Feature2Stmts":        "statements",
	"Feature3Exprs":        "values",
	"Feature4DataTypes":    "values",
	"Feature5ModuleSystem": "modules",
	"Combined":             "statements",
	"Integration":          "programs",
	"Liveness":             "liveness",
}

// uses are the topics that show in the code.
var uses = []struct {
	topic string
	in    *regexp.Regexp
}{
	{"liveness", regexp.MustCompile(`\b(hot|cold)\b`)},
	{"loops", regexp.MustCompile(`\b(while|foreach)\b`)},
	{"monitors", regexp.MustCompile(`\bspec\s+\w+\s+observes\b`)},
	{"states", regexp.MustCompile(`\b(goto|raise|defer|ignore)\b`)},
	{"values", regexp.MustCompile(`\b(map|set|seq)\[`)},
}

// Cases are the programs of the suite, in the repository at root.
func Cases(root string) ([]cases.Case, error) {
	programs, err := regressionTests(root)
	if err != nil {
		return nil, err
	}
	more, err := tutorialTests(root)
	if err != nil {
		return nil, err
	}
	proofs, err := proofTutorials(root)
	if err != nil {
		return nil, err
	}
	var out []cases.Case
	for _, pr := range slices.Concat(programs, more, proofs) {
		topics, err := pr.topics()
		if err != nil {
			return nil, err
		}
		c := cases.Case{ID: pr.id, Topics: topics, Run: pr.run}
		if pr.want == proof {
			c.Cores, c.Long = solvers, true
		}
		out = append(out, c)
	}
	return out, nil
}

// regressionTests are the folders with P files, below one that says what is true of them or as corrections.tsv has it.
func regressionTests(root string) ([]program, error) {
	corrected := map[string]string{}
	err := cases.EachRow(filepath.Join(root, "p", "corrections.tsv"), 3, func(f []string) error {
		if f[1] != clean && f[1] != bug {
			return fmt.Errorf("p/corrections.tsv: %s: want %s or %s, not %q", f[0], clean, bug, f[1])
		}
		corrected[f[0]] = f[1]
		return nil
	})
	if err != nil {
		return nil, err
	}
	var out []program
	seen := map[string]bool{}
	top := filepath.Join(root, filepath.FromSlash(regressions))
	err = eachP(top, func(file string) error {
		dir := filepath.Dir(file)
		if seen[dir] {
			return nil
		}
		seen[dir] = true
		rel, err := filepath.Rel(top, dir)
		if err != nil {
			return err
		}
		rel = filepath.ToSlash(rel)
		parts := strings.Split(rel, "/")
		pr := program{id: regressions + "/" + rel, about: features[parts[0]], dirs: []string{dir}, want: corrected[rel]}
		if pr.want == "" && len(parts) > 1 {
			pr.want = parts[1]
		}
		if !slices.Contains([]string{clean, bug, rejected}, pr.want) {
			return fmt.Errorf("%s isn't in a folder %s, %s or %s", pr.id, clean, bug, rejected)
		}
		delete(corrected, rel)
		if tests, err := os.ReadFile(filepath.Join(dir, "ExpectedParametricTests.txt")); err == nil { //nolint:gosec // a case
			pr.tests = strings.Fields(string(tests))
		}
		out = append(out, pr)
		return nil
	})
	for id := range corrected {
		return nil, fmt.Errorf("p/corrections.tsv: no case %s", id)
	}
	return out, err
}

// tutorialTests are the tutorials of tutorials.tsv.
func tutorialTests(root string) ([]program, error) {
	var out []program
	err := cases.EachRow(filepath.Join(root, "p", "tutorials.tsv"), 3, func(f []string) error {
		list := func(s string) []string { return strings.Fields(strings.TrimPrefix(s, "-")) }
		pr := program{id: tutorials + "/" + f[0], about: "programs", bugs: list(f[2])}
		for _, dir := range append([]string{f[0]}, list(f[1])...) {
			pr.dirs = append(pr.dirs, filepath.Join(root, filepath.FromSlash(tutorials), filepath.FromSlash(dir)))
		}
		out = append(out, pr)
		return nil
	})
	return out, err
}

// proofTutorials are the tutorials of proofs.tsv.
func proofTutorials(root string) ([]program, error) {
	var out []program
	err := cases.EachRow(filepath.Join(root, "p", "proofs.tsv"), 3, func(f []string) error {
		id := tutorials + "/Advanced/" + f[0]
		if len(out) == 0 || out[len(out)-1].id != id {
			out = append(out, program{id: id, about: "proofs", want: proof, dirs: []string{filepath.Join(root, filepath.FromSlash(id))}})
		}
		if f[1] != "-" {
			pr := &out[len(out)-1]
			pr.fails = append(pr.fails, f[1])
		}
		return nil
	})
	return out, err
}

// TopicsOf are the topics that show in P code.
func TopicsOf(src string) []string {
	var out []string
	for _, u := range uses {
		if u.in.MatchString(src) {
			out = append(out, u.topic)
		}
	}
	return out
}

func (pr program) topics() ([]string, error) {
	out := []string{pr.about}
	if pr.want == rejected {
		out = append(out, "rejected")
	}
	for _, dir := range pr.dirs {
		if err := eachP(dir, func(file string) error {
			src, err := os.ReadFile(file) //nolint:gosec // a case
			for _, t := range TopicsOf(string(src)) {
				if !slices.Contains(out, t) {
					out = append(out, t)
				}
			}
			return err
		}); err != nil {
			return nil, err
		}
	}
	return out, nil
}

// eachP calls f with every P file below dir.
func eachP(dir string, f func(string) error) error {
	return filepath.WalkDir(dir, func(file string, d fs.DirEntry, err error) error {
		if err != nil || d.IsDir() || filepath.Ext(file) != ".p" {
			return err
		}
		return f(file)
	})
}
