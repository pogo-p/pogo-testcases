package cases

import (
	"fmt"
	"os"
	"path/filepath"
	"strings"
)

// Small is a suite of one-screen programs, <dir>/<topic>/<name>.p below root. read makes a case of one, and says whether pogo must find
// something in it: its name starts with bad_ then, else with ok_.
func Small(root, dir string, read func(file, src string) (c Case, bad bool, err error)) ([]Case, error) {
	files, err := filepath.Glob(filepath.Join(root, filepath.FromSlash(dir), "*", "*.p"))
	if err != nil {
		return nil, err
	}
	var out []Case
	for _, file := range files {
		src, err := os.ReadFile(file) //nolint:gosec // a case
		if err != nil {
			return nil, err
		}
		c, bad, err := read(file, string(src))
		if err != nil {
			return nil, fmt.Errorf("%s: %w", file, err)
		}
		name, topic, prefix := filepath.Base(file), filepath.Base(filepath.Dir(file)), "ok_"
		if bad {
			prefix = "bad_"
		}
		if !strings.HasPrefix(name, prefix) {
			return nil, fmt.Errorf("%s: by what it says of itself, its name must start with %s", file, prefix)
		}
		c.ID, c.Topics = dir+"/"+topic+"/"+name, append([]string{topic}, c.Topics...)
		out = append(out, c)
	}
	return out, nil
}

// AsItSays is the Got of a program that did what it says of itself.
const AsItSays = "as it says"

// Worse is r, which is about what, if its outcome is worse than that of worst.
func Worse(worst, r Result, what string) Result {
	if r.Outcome <= worst.Outcome {
		return worst
	}
	r.Got = what + r.Got
	return r
}
