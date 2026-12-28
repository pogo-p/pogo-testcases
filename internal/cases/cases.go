// Package cases is what every suite has in common: a case with what is true of it, the choice of some, and the comparison
// with what pogo is known to get wrong.
package cases

import (
	"bufio"
	"context"
	"fmt"
	"os"
	"path"
	"path/filepath"
	"slices"
	"strings"
	"time"
)

// Case is a program that pogo gives a verdict on.
type Case struct {
	ID     string   // its path in this repository, with /
	Topics []string // what it is about, each one of topics.tsv
	Run    func(context.Context, Env) Result
	Cores  int  // what it may use, 0: 2
	Long   bool // it may take minutes: it runs only with -long or a path
}

// Env is what a case runs with.
type Env struct {
	Pogo string // the binary
	Dir  string // an empty folder of the case's own

	Cores int           // for pogo to use
	Limit time.Duration // of each run of pogo, 0: 2 minutes
}

// Outcome compares pogo's verdict with what is true.
type Outcome int

// The outcomes, the best first.
const (
	Right  Outcome = iota
	Open           // pogo can't tell, or isn't sure
	Wrong          // it says what isn't so
	Broken         // it gave no verdict: it failed, or was stopped
)

func (o Outcome) String() string { return [...]string{"right", "open", "wrong", "broken"}[o] }

// Result is what pogo said of a case.
type Result struct {
	Got     string // in a word or two, for the list of known failures
	Outcome Outcome
	Why     string // for a person to read
}

// Topics reads the topics and what each is, from topics.tsv.
func Topics(file string) (map[string]string, error) {
	out := map[string]string{}
	err := EachRow(file, 2, func(f []string) error {
		if out[f[0]] != "" {
			return fmt.Errorf("%s: topic %s is there twice", file, f[0])
		}
		out[f[0]] = f[1]
		return nil
	})
	return out, err
}

// CheckTopics is an error if a case has no topic, or one that topics hasn't.
func CheckTopics(all []Case, topics map[string]string) error {
	for _, c := range all {
		if len(c.Topics) == 0 {
			return fmt.Errorf("%s has no topic", c.ID)
		}
		for _, t := range c.Topics {
			if topics[t] == "" {
				return fmt.Errorf("%s: no topic %q in topics.tsv", c.ID, t)
			}
		}
	}
	return nil
}

// Select is the cases at or below one of paths (none: all) that have one of topics (none: any), and of those every nth.
func Select(all []Case, paths, topics []string, nth int) ([]Case, error) {
	var out []Case
	used := map[string]bool{}
	for _, c := range all {
		at := len(paths) == 0
		for _, p := range paths {
			if clean := path.Clean(filepath.ToSlash(p)); clean == "." || c.ID == clean || strings.HasPrefix(c.ID, clean+"/") {
				at, used[p] = true, true
			}
		}
		if at && (len(topics) == 0 || slices.ContainsFunc(topics, func(t string) bool { return slices.Contains(c.Topics, t) })) {
			out = append(out, c)
		}
	}
	for _, p := range paths {
		if !used[p] {
			return nil, fmt.Errorf("no case at %s", p)
		}
	}
	if nth > 1 {
		var some []Case
		for i := 0; i < len(out); i += nth {
			some = append(some, out[i])
		}
		out = some
	}
	return out, nil
}

// EachRow calls f with the fields of each line of a file of tab-separated values; # starts a comment line.
func EachRow(file string, fields int, f func([]string) error) error {
	r, err := os.Open(file) //nolint:gosec // the user's own file
	if err != nil {
		return err
	}
	defer func() { _ = r.Close() }()
	n := 0
	lines := bufio.NewScanner(r)
	for lines.Scan() {
		n++
		if line := lines.Text(); line != "" && !strings.HasPrefix(line, "#") {
			row := strings.Split(line, "\t")
			if len(row) != fields {
				return fmt.Errorf("%s:%d: want %d fields with tabs between, not %d", file, n, fields, len(row))
			}
			if err := f(row); err != nil {
				return err
			}
		}
	}
	return lines.Err()
}
