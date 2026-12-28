package gosuite

import (
	"bytes"
	"context"
	"fmt"
	"os"
	"os/exec"
	"path/filepath"
	"regexp"
	"syscall"
	"time"
)

// Truth is what a program did, run by run.
type Truth struct {
	Runs  map[string]int // by how it ended
	Wrong string         // how that goes against its want line, or ""
}

const (
	settle  = 400 * time.Millisecond // before the first signal, for the program to get to its waits
	between = 200 * time.Millisecond // from one signal to the next
	patient = 5 * time.Second        // a program that hasn't ended by then hangs

	memory = "4000000" // KB a program may take
)

var signals = map[string]os.Signal{"TERM": syscall.SIGTERM, "INT": syscall.SIGINT, "HUP": syscall.SIGHUP}

var crash = regexp.MustCompile(`(?m)^(panic|fatal error): `)

// Try builds the program in dir and runs it runs times with its signals; env is added to its environment.
func (pr Program) Try(ctx context.Context, dir string, runs int, env ...string) (Truth, error) {
	t := Truth{Runs: map[string]int{}}
	if err := pr.copyTo(dir); err != nil {
		return t, err
	}
	bin := filepath.Join(dir, "prog")
	build := exec.CommandContext(ctx, "go", "build", "-o", bin, ".") //nolint:gosec // a case
	build.Dir = dir
	if out, err := build.CombinedOutput(); err != nil {
		return t, fmt.Errorf("%w: %s", err, out)
	}
	for range runs {
		how, err := pr.once(ctx, bin, dir, env)
		if err != nil {
			return t, err
		}
		t.Runs[how]++
	}
	seen := t.Runs[pr.Want.Ends]
	if pr.Want.Rarely {
		seen += t.Runs[Exits]
	}
	if seen < runs {
		t.Wrong = fmt.Sprintf("it says %s, but in %d runs: %v", pr.Want.Ends, runs, t.Runs)
	}
	return t, nil
}

// once is how one run ends.
func (pr Program) once(ctx context.Context, bin, dir string, env []string) (string, error) {
	cmd := exec.Command("sh", "-c", "ulimit -v "+memory+"; exec \"$0\"", bin) //nolint:gosec,noctx // the case; it gets its signals below
	var out bytes.Buffer
	cmd.Dir, cmd.Env, cmd.Stdout, cmd.Stderr = dir, append(os.Environ(), env...), &out, &out
	if err := cmd.Start(); err != nil {
		return "", err
	}
	ended := make(chan struct{})
	go func() { _ = cmd.Wait(); close(ended) }()
	wait := func(d time.Duration) bool {
		select {
		case <-ended:
			return true
		case <-ctx.Done():
		case <-time.After(d):
		}
		return false
	}
	pause := settle
	for _, s := range pr.Want.Signals {
		if wait(pause) {
			break
		}
		if signals[s] == nil {
			_ = cmd.Process.Kill()
			return "", fmt.Errorf("%s: no signal %s", pr.ID, s)
		}
		_ = cmd.Process.Signal(signals[s]) // it may have ended just now
		pause = between
	}
	if !wait(patient) {
		_ = cmd.Process.Kill()
		<-ended
		return Hangs, ctx.Err()
	}
	if crash.Match(out.Bytes()) {
		return Crashes, nil
	}
	if how := cmd.ProcessState.String(); how == "signal: killed" {
		return how, nil // by the system, for one: out of memory
	}
	return Exits, nil
}
