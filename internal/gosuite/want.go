// Package gosuite is the suite of `pogo gen`: Go programs that are told to stop, in gen/small and gen/services.
package gosuite

import (
	"errors"
	"fmt"
	"os"
	"regexp"
	"slices"
	"strings"
)

// Want is what a program really does once it gets its signals.
type Want struct {
	Ends    string   // exits, hangs or crashes
	Loses   bool     // main returns while a goroutine still has a call to make: the test Workers is about that
	Rarely  bool     // it hangs or crashes in some runs only
	Signals []string // without SIG, sent one after the other
}

// How a program ends.
const (
	Exits   = "exits"
	Hangs   = "hangs"
	Crashes = "crashes"
)

const wantMark = "// want: " // of a main.go's first line

// read is what file, a case's main.go, says of the case, and the topics of what it uses.
func read(file string) (w Want, uses []string, err error) {
	src, err := os.ReadFile(file) //nolint:gosec // a case
	if err != nil {
		return w, nil, err
	}
	first, code, _ := strings.Cut(string(src), "\n")
	s, ok := strings.CutPrefix(first, wantMark)
	if !ok {
		return w, nil, fmt.Errorf("%s: the first line isn't %q", file, wantMark+"...")
	}
	if w, err = parseWant(s); err != nil {
		return w, nil, fmt.Errorf("%s: %w", file, err)
	}
	return w, usesOf(code), nil
}

// uses are the topics that show in what the code calls. Channels and loops aren't among them, as most programs have both.
var uses = []struct {
	topic string
	in    *regexp.Regexp
}{
	{"contexts", regexp.MustCompile(`context\.(With|AfterFunc)`)},
	{"flags", regexp.MustCompile(`atomic\.`)},
	{"http", regexp.MustCompile(`http\.`)},
	{"io", regexp.MustCompile(`\b(net|exec|bufio)\.|\bio\.Pipe|os\.(Pipe|Stdin)`)},
	{"locks", regexp.MustCompile(`sync\.(Mutex|RWMutex|NewCond|Cond|Once)|semaphore\.`)},
	{"panics", regexp.MustCompile(`\b(panic|recover)\(|runtime\.Goexit|log\.Panic`)},
	{"signals", regexp.MustCompile(`signal\.(Notify|Stop|Reset|Ignore)\(`)},
	{"timers", regexp.MustCompile(`time\.(NewTimer|NewTicker|Tick|After|AfterFunc)\(`)},
	{"waitgroups", regexp.MustCompile(`sync\.WaitGroup|errgroup\.`)},
}

func usesOf(code string) []string {
	var out []string
	for _, u := range uses {
		if u.in.MatchString(code) {
			out = append(out, u.topic)
		}
	}
	return out
}

// parseWant reads "hangs, rarely, on TERM HUP".
func parseWant(s string) (Want, error) {
	w := Want{Signals: []string{"TERM"}}
	for i, part := range strings.Split(s, ", ") {
		signals, on := strings.CutPrefix(part, "on ")
		switch {
		case i == 0 && slices.Contains([]string{Exits, Hangs, Crashes}, part):
			w.Ends = part
		case i == 0:
			return w, fmt.Errorf("%q: want exits, hangs or crashes first", s)
		case part == "loses work":
			w.Loses = true
		case part == "rarely":
			w.Rarely = true
		case on:
			w.Signals = strings.Fields(signals)
		default:
			return w, fmt.Errorf("%q: what is %q?", s, part)
		}
	}
	if w.Rarely && w.Ends == Exits {
		return w, errors.New("exits, rarely: say what it does in the other runs")
	}
	if w.Loses && w.Ends != Exits {
		return w, fmt.Errorf("%q: only a program that exits loses work", s)
	}
	return w, nil
}

// named is an error if the name of a case, ok_ or bad_, says something else than w.
func (w Want) named(name string) error {
	good := w.Ends == Exits && !w.Loses
	if strings.HasPrefix(name, "ok_") && good || strings.HasPrefix(name, "bad_") && !good {
		return nil
	}
	return fmt.Errorf("%s: a case that exits without losing work is named ok_, any other bad_", name)
}
