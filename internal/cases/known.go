package cases

import (
	"cmp"
	"fmt"
	"maps"
	"os"
	"slices"
	"strings"
)

// Known is what pogo is known not to get right, by case. The list belongs to the version of pogo, so it is in pogo's repository.
type Known map[string]Gap

// Gap is one of them.
type Gap struct {
	Got string // the Result's
	Why string // needed for a wrong verdict
}

const knownHead = "# Cases pogo doesn't get right yet: the case, what pogo says, why (or -). `testcases run -known <this file> -update` writes it again.\n"

const noWhy = "-" // an empty column would end the line in a tab, which editors drop

// ReadKnown reads the list; no file is an empty one.
func ReadKnown(file string) (Known, error) {
	out := Known{}
	if file == "" {
		return out, nil
	}
	err := EachRow(file, 3, func(f []string) error {
		if _, twice := out[f[0]]; twice {
			return fmt.Errorf("%s: %s is there twice", file, f[0])
		}
		if f[2] == noWhy {
			f[2] = ""
		}
		out[f[0]] = Gap{f[1], f[2]}
		return nil
	})
	if os.IsNotExist(err) {
		err = nil
	}
	return out, err
}

// Write writes the list, by case.
func (k Known) Write(file string) error {
	var b strings.Builder
	b.WriteString(knownHead)
	for _, id := range slices.Sorted(maps.Keys(k)) {
		fmt.Fprintf(&b, "%s\t%s\t%s\n", id, k[id].Got, cmp.Or(k[id].Why, noWhy))
	}
	return os.WriteFile(file, []byte(b.String()), 0o644) //nolint:gosec // a file of the repository
}

// Differs is what is unexpected about r, or "": a verdict that isn't right and not known, or a known one that has changed.
func (k Known) Differs(id string, r Result) string {
	gap, known := k[id]
	switch {
	case r.Outcome == Right && known:
		return fmt.Sprintf("right now, but known as %q: take it off the list", gap.Got)
	case r.Outcome == Right:
		return ""
	case !known:
		return "not known"
	case gap.Got != r.Got:
		return fmt.Sprintf("known as %q", gap.Got)
	case r.Outcome != Open && gap.Why == "":
		return "known, but the list doesn't say why"
	}
	return ""
}

// Update is k with what the results say of their cases; the reasons stay where the verdict does.
func (k Known) Update(results map[string]Result) {
	for id, r := range results {
		switch gap := k[id]; {
		case r.Outcome == Right:
			delete(k, id)
		case gap.Got != r.Got:
			k[id] = Gap{Got: r.Got}
		}
	}
}
