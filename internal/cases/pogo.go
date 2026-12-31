package cases

import (
	"bytes"
	"cmp"
	"context"
	"encoding/json"
	"fmt"
	"os"
	"os/exec"
	"strings"
	"time"
)

// limit ends a pogo that doesn't end, unless the case has its own: its memory limit should stop it long before.
const limit = 2 * time.Minute

// Answer is what a run of pogo gave.
type Answer struct {
	Out  []byte // stdout
	Err  string // the first line of stderr
	Code int    // see pogo's docs/config.md: 1 is a bug found, 3 a program with an error
}

// Ask runs pogo in the case's folder. The result is nil if pogo ended by itself.
func (e Env) Ask(ctx context.Context, args ...string) (Answer, *Result) {
	most := cmp.Or(e.Limit, limit)
	ctx, cancel := context.WithTimeout(ctx, most)
	defer cancel()
	cmd := exec.CommandContext(ctx, e.Pogo, args...) //nolint:gosec // the pogo to test
	cmd.Dir, cmd.Env = e.Dir, append(os.Environ(), fmt.Sprint("GOMAXPROCS=", cmp.Or(e.Cores, 2)), "GOFLAGS=-mod=mod", "GOWORK=off")
	var out, errs bytes.Buffer
	cmd.Stdout, cmd.Stderr = &out, &errs
	err := cmd.Run()
	first, _, _ := strings.Cut(errs.String(), "\n")
	a := Answer{Out: out.Bytes(), Err: first, Code: cmd.ProcessState.ExitCode()} // -1 if it didn't start
	switch {
	case ctx.Err() != nil:
		return a, &Result{Got: "stopped", Outcome: Open, Why: "no verdict in " + most.String()}
	case a.Code < 0:
		return a, &Result{Got: "killed", Outcome: Broken, Why: err.Error()}
	}
	return a, nil
}

// Lines runs a pogo command that prints JSON, a T each line. The result is nil if it gave its verdict.
func Lines[T any](ctx context.Context, e Env, args ...string) ([]T, *Result) {
	a, none := e.Ask(ctx, args...)
	if none != nil {
		return nil, none
	}
	if a.Code > 1 {
		return nil, &Result{Got: fmt.Sprintf("exit %d", a.Code), Outcome: Broken, Why: a.Err}
	}
	var out []T
	for line := range bytes.Lines(a.Out) {
		var v T
		if err := json.Unmarshal(line, &v); err != nil {
			return nil, &Result{Got: "no JSON", Outcome: Broken, Why: string(line)}
		}
		out = append(out, v)
	}
	return out, nil
}

// Test is a line of pogo check --format json.
type Test struct {
	Test   string
	Bug    *struct{ Msg string }
	Proven bool
}

// Check runs pogo check.
func Check(ctx context.Context, e Env, args ...string) ([]Test, *Result) {
	return Lines[Test](ctx, e, append([]string{"check", "--format", "json"}, args...)...)
}

// Proofs is what pogo verify --format json prints.
type Proofs struct {
	Proofs []struct {
		Name     string
		Failures []Unproved
	}
	Unproven        []string `json:"unproven_premises"`
	Counterexamples []Trace
	Exhausted       bool // it saw every state that can be reached
}

// Unproved is what of a step pogo couldn't prove, and its file:line:column.
type Unproved struct{ Step, What, At string }

// Trace is steps to a failure, or with Induction, to a step that breaks an invariant from a state that may not be reachable.
type Trace struct {
	What, Induction  string
	At               struct{ Line int }
	Replayed, Broken bool // the interpreter runs its steps, and fails as it does
	Explicit         bool // the interpreter found it
}

// Verify runs pogo verify on one program.
func Verify(ctx context.Context, e Env, args ...string) (Proofs, *Result) {
	out, none := Lines[Proofs](ctx, e, append([]string{"verify", "--format", "json"}, args...)...)
	if none != nil {
		return Proofs{}, none
	}
	if len(out) != 1 {
		return Proofs{}, &Result{Got: "no JSON", Outcome: Broken, Why: fmt.Sprintf("%d lines", len(out))}
	}
	return out[0], nil
}
