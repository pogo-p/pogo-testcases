// Package checksuite is a suite of `pogo check`: small P programs in check/small that say what each of their tests ends in.
package checksuite

import (
	"fmt"
	"regexp"
	"strings"

	"github.com/pogo-p/pogo-testcases/internal/cases"
)

const small = "check/small"

// program is one file, with what it says of itself.
type program struct {
	file    string
	set     []string // the settings of check that it asks for
	wants   map[string]want
	refused string // what pogo says when it refuses the program; empty: it runs
	rare    bool   // random schedules needn't find its bugs
}

// want is what one test ends in.
type want struct {
	verdict verdict
	msg     string   // a part of the bug's message
	says    []string // what else pogo prints about it
}

// verdict is the start of what pogo check -x says about a test, without "ok".
type verdict string

const (
	bug    verdict = "BUG"
	proven verdict = "proven"
	within verdict = "within limits" // proven, but the model says that it leaves something out
	tested verdict = "tested"        // the search doesn't come to its end
)

// line is `// want: <test>: <verdict> <message>`, `// says: <test>: <text>`, `// check: <settings>`, `// refused: <text>` or `// rare`.
var line = regexp.MustCompile(`(?m)^// (?:(want|says): (\w+): (.*)|(check|refused): (.*)|(rare))$`)

// Cases are the programs check/small/<topic>/<name>.p: bad_ ones have a test with a bug, or are refused, ok_ ones don't.
func Cases(root string) ([]cases.Case, error) {
	return cases.Small(root, small, func(file, src string) (cases.Case, bool, error) {
		pr, err := read(src)
		pr.file = file
		return cases.Case{Run: pr.run}, pr.fails(), err
	})
}

func (pr program) fails() bool {
	for _, w := range pr.wants {
		if w.verdict == bug {
			return true
		}
	}
	return pr.refused != ""
}

// read finds what src says of itself.
func read(src string) (program, error) {
	pr := program{wants: map[string]want{}}
	for _, m := range line.FindAllStringSubmatch(src, -1) {
		switch test, text := m[2], m[3]; m[1] + m[4] + m[6] {
		case "want":
			if _, twice := pr.wants[test]; twice {
				return pr, fmt.Errorf("two lines say what %s ends in", test)
			}
			w := want{}
			for _, v := range []verdict{bug, proven, within, tested} {
				if rest, ok := strings.CutPrefix(text, string(v)); ok {
					w = want{verdict: v, msg: strings.TrimSpace(rest)}
				}
			}
			if w.verdict == "" || (w.msg != "") != (w.verdict == bug) {
				return pr, fmt.Errorf("%s can't end in %q", test, text)
			}
			pr.wants[test] = w
		case "says":
			w, ok := pr.wants[test]
			if !ok {
				return pr, fmt.Errorf("no line above says what %s ends in", test)
			}
			w.says = append(w.says, text)
			pr.wants[test] = w
		case "check":
			pr.set = strings.Fields(m[5])
		case "refused":
			pr.refused = m[5]
		case "rare":
			pr.rare = true
		}
	}
	if (len(pr.wants) == 0) == (pr.refused == "") {
		return pr, fmt.Errorf("it needs lines `// want: <test>: <verdict>`, or one `// refused: <text>`")
	}
	return pr, nil
}
