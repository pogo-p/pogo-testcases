// Command testcases runs a pogo binary on programs whose true result is known, and compares.
package main

import (
	"context"
	"errors"
	"flag"
	"fmt"
	"io"
	"maps"
	"os"
	"os/exec"
	"os/signal"
	"path/filepath"
	"runtime"
	"slices"
	"strings"
	"sync"
	"text/tabwriter"
	"time"

	"github.com/pogo-p/pogo-testcases/internal/cases"
	"github.com/pogo-p/pogo-testcases/internal/checksuite"
	"github.com/pogo-p/pogo-testcases/internal/gosuite"
	"github.com/pogo-p/pogo-testcases/internal/psuite"
	"github.com/pogo-p/pogo-testcases/internal/tlasuite"
	"github.com/pogo-p/pogo-testcases/internal/verifysuite"
)

const usage = `usage: testcases <command> [flags] [path ...]

  run     compare pogo's verdicts with what is true; exit 1 on a difference that isn't known
  truth   run the Go programs for real, and compare with what their main.go says; exit 1 on a difference
  list    the cases with their topics
  topics  the topics, and how many cases each has

A path is a suite, a folder or a case: gen, gen/small/loops, gen/small/loops/bad_by_two.
`

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt)
	code := command(ctx, os.Args[1:], os.Stdout, os.Stderr)
	stop()
	os.Exit(code)
}

type options struct {
	root, topic, pogo, known, out string
	nth, jobs, runs               int
	update, verbose, long         bool
	nats                          string
}

func command(ctx context.Context, args []string, stdout, stderr io.Writer) int {
	if len(args) == 0 || !slices.Contains([]string{"run", "truth", "list", "topics"}, args[0]) {
		fmt.Fprint(stderr, usage)
		return 2
	}
	var o options
	fs := flag.NewFlagSet(args[0], flag.ContinueOnError)
	fs.SetOutput(stderr)
	fs.Usage = func() { fmt.Fprint(stderr, usage, "\nflags:\n"); fs.PrintDefaults() }
	fs.StringVar(&o.root, "root", ".", "the checkout of pogo-testcases")
	fs.StringVar(&o.topic, "topic", "", "only cases with one of these topics, with commas between")
	fs.IntVar(&o.nth, "every", 1, "only every nth of the chosen cases")
	switch args[0] {
	case "run":
		fs.StringVar(&o.pogo, "pogo", "pogo", "the pogo to test")
		fs.StringVar(&o.known, "known", "", "a list of the cases this pogo is known not to get right")
		fs.BoolVar(&o.long, "long", false, "with no path, run the cases that may take minutes too: the TLA+ specs")
		fs.BoolVar(&o.update, "update", false, "write the -known list again from this run")
		fs.StringVar(&o.out, "out", "", "keep each case's files here (default: a temporary folder)")
		fs.BoolVar(&o.verbose, "v", false, "print every case")
		fs.IntVar(&o.jobs, "j", max(1, runtime.NumCPU()/4), "cases at once, of 2 cores and 1 GB; a proof counts as 4, and may take 10 GB")
	case "truth":
		fs.IntVar(&o.runs, "n", 5, "runs of each program")
		fs.StringVar(&o.nats, "nats", "nats-server", "the NATS server that some services need")
		fs.BoolVar(&o.verbose, "v", false, "print every case")
		fs.IntVar(&o.jobs, "j", 2*runtime.NumCPU(), "programs at once; they mostly wait")
	}
	var paths []string
	for rest := args[1:]; len(rest) > 0; { // flags may come after a path too
		if err := fs.Parse(rest); err != nil {
			if errors.Is(err, flag.ErrHelp) {
				return 0
			}
			return 2
		}
		if rest = fs.Args(); len(rest) > 0 {
			paths, rest = append(paths, rest[0]), rest[1:]
		}
	}
	code, err := o.do(ctx, args[0], paths, stdout)
	if err != nil {
		fmt.Fprintln(stderr, "testcases:", err)
		return 2
	}
	return code
}

func (o options) do(ctx context.Context, name string, paths []string, stdout io.Writer) (int, error) {
	var err error
	if o.root, err = filepath.Abs(o.root); err != nil { // pogo runs in the case's own folder
		return 0, err
	}
	programs, err := gosuite.Programs(o.root)
	if err != nil {
		return 0, err
	}
	var all []cases.Case
	byID := map[string]gosuite.Program{}
	for _, pr := range programs {
		all, byID[pr.ID] = append(all, pr.Case()), pr
	}
	if name != "truth" { // only Go programs run for real
		for _, suite := range []func(string) ([]cases.Case, error){checksuite.Cases, psuite.Cases, tlasuite.Cases, verifysuite.Cases} {
			more, err := suite(o.root)
			if err != nil {
				return 0, err
			}
			all = append(all, more...)
		}
	}
	topics, err := cases.Topics(filepath.Join(o.root, "topics.tsv"))
	if err != nil {
		return 0, err
	}
	if err := cases.CheckTopics(all, topics); err != nil {
		return 0, err
	}
	var some []string
	if o.topic != "" {
		some = strings.Split(o.topic, ",")
	}
	for _, t := range some {
		if topics[t] == "" {
			return 0, fmt.Errorf("no topic %q: `testcases topics` lists them", t)
		}
	}
	chosen, err := cases.Select(all, paths, some, o.nth)
	if err != nil {
		return 0, err
	}
	if len(chosen) == 0 {
		return 0, errors.New("no case has that topic there")
	}
	switch name {
	case "list":
		for _, c := range chosen {
			fmt.Fprintf(stdout, "%s\t%s\n", c.ID, strings.Join(c.Topics, ", "))
		}
		return 0, nil
	case "topics":
		n := map[string]int{}
		for _, c := range chosen {
			for _, t := range c.Topics {
				n[t]++
			}
		}
		w := tabwriter.NewWriter(stdout, 0, 0, 2, ' ', 0)
		for _, t := range slices.Sorted(maps.Keys(topics)) {
			fmt.Fprintf(w, "%s\t%d\t%s\n", t, n[t], topics[t])
		}
		return 0, w.Flush()
	case "truth":
		return o.truth(ctx, chosen, byID, stdout)
	}
	if len(paths) == 0 && !o.long {
		short := slices.DeleteFunc(slices.Clone(chosen), func(c cases.Case) bool { return c.Long })
		if n := len(chosen) - len(short); n > 0 {
			fmt.Fprintf(stdout, "%d long cases are left out: -long or a path runs them\n", n)
		}
		chosen = short
	}
	return o.run(ctx, chosen, stdout)
}

// each calls f for every case, o.jobs at once, each with an empty folder below dir that only -out keeps.
func (o options) each(ctx context.Context, chosen []cases.Case, dir string, f func(cases.Case, string) error) error {
	slots := make(chan struct{}, o.jobs) // of 2 cores
	var wg sync.WaitGroup
	var mu sync.Mutex
	var errs []error
	for _, c := range chosen {
		needs := min(max(1, c.Cores/2), o.jobs)
		for range needs { // only this loop takes slots, so no two cases wait for each other's
			slots <- struct{}{}
		}
		if ctx.Err() != nil {
			break
		}
		wg.Go(func() {
			own := filepath.Join(dir, filepath.FromSlash(c.ID))
			err := os.RemoveAll(own) //nolint:gosec // below the user's own -out
			if err == nil {
				err = os.MkdirAll(own, 0o750) //nolint:gosec // the same
			}
			if err == nil {
				err = f(c, own)
			}
			if err == nil && o.out == "" {
				err = os.RemoveAll(own) //nolint:gosec // the same
			}
			if err != nil {
				mu.Lock()
				errs = append(errs, fmt.Errorf("%s: %w", c.ID, err))
				mu.Unlock()
			}
			for range needs {
				<-slots
			}
		})
	}
	wg.Wait()
	return errors.Join(append(errs, ctx.Err())...)
}

func (o options) run(ctx context.Context, chosen []cases.Case, stdout io.Writer) (int, error) {
	bin, err := exec.LookPath(o.pogo)
	if err != nil {
		return 0, err
	}
	if bin, err = filepath.Abs(bin); err != nil {
		return 0, err
	}
	if o.update && o.known == "" {
		return 0, errors.New("-update writes the list that -known names")
	}
	known, err := cases.ReadKnown(o.known)
	if err != nil {
		return 0, err
	}
	dir := o.out
	if dir == "" {
		if dir, err = os.MkdirTemp("", "testcases-"); err != nil {
			return 0, err
		}
		defer func() { _ = os.RemoveAll(dir) }()
	} else if dir, err = filepath.Abs(dir); err != nil {
		return 0, err
	}
	start := time.Now()
	var mu sync.Mutex
	results := map[string]cases.Result{}
	if err := o.each(ctx, chosen, dir, func(c cases.Case, own string) error {
		r := c.Run(ctx, cases.Env{Pogo: bin, Dir: own, Cores: c.Cores})
		mu.Lock()
		defer mu.Unlock()
		results[c.ID] = r
		return nil
	}); err != nil {
		return 0, err
	}
	differ, count := 0, map[cases.Outcome]int{}
	for _, c := range chosen {
		r := results[c.ID]
		count[r.Outcome]++
		why := known.Differs(c.ID, r)
		if why != "" {
			differ++
			fmt.Fprintf(stdout, "%-6s %s: %s (%s)\n       %s\n", r.Outcome, c.ID, r.Got, why, r.Why)
		} else if o.verbose {
			fmt.Fprintf(stdout, "%-6s %s: %s\n", r.Outcome, c.ID, r.Got)
		}
	}
	fmt.Fprintf(stdout, "%d cases in %s: %d right, %d open, %d wrong, %d broken; %d not as known\n", len(chosen), time.Since(start).Round(time.Second),
		count[cases.Right], count[cases.Open], count[cases.Wrong], count[cases.Broken], differ)
	if o.update {
		known.Update(results)
		return 0, known.Write(o.known)
	}
	if differ > 0 {
		return 1, nil
	}
	return 0, nil
}

func (o options) truth(ctx context.Context, chosen []cases.Case, byID map[string]gosuite.Program, stdout io.Writer) (int, error) {
	dir, err := os.MkdirTemp("", "testcases-")
	if err != nil {
		return 0, err
	}
	defer func() { _ = os.RemoveAll(dir) }()
	var env []string
	if slices.ContainsFunc(chosen, func(c cases.Case) bool { return byID[c.ID].NATS() }) {
		url, stop, err := gosuite.Feed(ctx, o.root, dir, o.nats)
		if err != nil {
			return 0, err
		}
		defer stop()
		env = append(env, "NATS_URL="+url)
	}
	var mu sync.Mutex
	wrong := 0
	err = o.each(ctx, chosen, dir, func(c cases.Case, own string) error {
		t, err := byID[c.ID].Try(ctx, own, o.runs, env...)
		if err != nil {
			return err
		}
		mu.Lock()
		defer mu.Unlock()
		if t.Wrong != "" {
			wrong++
			fmt.Fprintf(stdout, "wrong %s: %s\n", c.ID, t.Wrong)
		} else if o.verbose {
			fmt.Fprintf(stdout, "right %s: %v\n", c.ID, t.Runs)
		}
		return nil
	})
	if err != nil {
		return 0, err
	}
	fmt.Fprintf(stdout, "%d programs, %d not as they say\n", len(chosen), wrong)
	if wrong > 0 {
		return 1, nil
	}
	return 0, nil
}
