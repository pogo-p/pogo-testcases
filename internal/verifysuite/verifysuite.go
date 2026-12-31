// Package verifysuite is a suite of `pogo verify`: small P programs in verify/small that say in which lines they can fail.
package verifysuite

import (
	"fmt"
	"os"
	"path/filepath"
	"regexp"
	"slices"
	"strings"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

const small = "verify/small"

// program is one file, with what it says of itself.
type program struct {
	file  string
	set   []string        // pogo's settings that it asks for
	marks map[string]mark // by place
}

// mark is what a line ends in, if it doesn't simply hold.
type mark string

const (
	fails    mark = "fails"    // some run fails there
	unproved mark = "unproved" // it holds, but a proof would need an invariant that the program doesn't have
	endless  mark = "endless"  // a loop that never ends: no proof says so, and a search may
)

var (
	marked     = regexp.MustCompile(`// (fails|unproved|endless)$`)
	invariant  = regexp.MustCompile(`^\s*invariant (\w+)`)
	verifyLine = regexp.MustCompile(`(?m)^// verify: (.*)$`)
)

// Cases are the programs verify/small/<topic>/<name>.p: ok_ ones can't fail, bad_ ones can.
func Cases(root string) ([]cases.Case, error) {
	files, err := filepath.Glob(filepath.Join(root, filepath.FromSlash(small), "*", "*.p"))
	if err != nil {
		return nil, err
	}
	var out []cases.Case
	for _, file := range files {
		src, err := os.ReadFile(file) //nolint:gosec // a case
		if err != nil {
			return nil, err
		}
		pr, name, topic := read(string(src)), filepath.Base(file), filepath.Base(filepath.Dir(file))
		pr.file = file
		prefix := "ok_"
		if len(pr.at(fails)) > 0 {
			prefix = "bad_"
		}
		if !strings.HasPrefix(name, prefix) {
			return nil, fmt.Errorf("%s: %d lines end in // fails, so its name must start with %s", file, len(pr.at(fails)), prefix)
		}
		out = append(out, cases.Case{ID: small + "/" + topic + "/" + name, Topics: []string{topic, "proofs"}, Run: pr.run})
	}
	return out, nil
}

// read finds the marks in src, and the settings of a line "// verify: machines=2 depth=4".
func read(src string) program {
	pr := program{marks: map[string]mark{}}
	for i, line := range strings.Split(src, "\n") {
		m := marked.FindStringSubmatch(line)
		if m == nil {
			continue
		}
		what := ""
		if inv := invariant.FindStringSubmatch(line); inv != nil {
			what = "invariant " + inv[1]
		}
		pr.marks[place(what, i+1)] = mark(m[1])
	}
	if m := verifyLine.FindStringSubmatch(src); m != nil {
		for kv := range strings.FieldsSeq(m[1]) {
			pr.set = append(pr.set, "--set", "verify."+kv)
		}
	}
	return pr
}

// at are the places with mark m.
func (pr program) at(m mark) []string {
	var out []string
	for at, is := range pr.marks {
		if is == m {
			out = append(out, at)
		}
	}
	slices.Sort(out)
	return out
}

// place names what can fail: an invariant by its name, as any step may break it, and all else by its line.
func place(what string, line int) string {
	if strings.HasPrefix(what, "invariant ") {
		return what
	}
	return fmt.Sprint("line ", line)
}
