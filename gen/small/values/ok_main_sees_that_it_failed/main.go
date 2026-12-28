// want: exits

package main

import (
	"context"
	"net"
	"os/signal"
	"sync"
	"syscall"
)

var wg sync.WaitGroup
var up, never = make(chan int), make(chan int)

func all(ts ...func()) {
	for _, f := range ts {
		wg.Go(f)
	}
}
func each(ts []func()) {
	for _, f := range ts {
		f()
	}
}

type srv struct {
	up    chan int
	extra func(context.Context) error
}
type tr struct {
	wg     sync.WaitGroup
	ctx    context.Context
	cancel context.CancelCauseFunc
}

func (t *tr) start(ts ...func(context.Context) error) {
	for _, f := range ts {
		t.wg.Go(func() {
			if err := f(t.ctx); err != nil {
				t.cancel(err)
			}
		})
	}
}
func runAll(ctx context.Context, ts ...func(context.Context) error) error {
	c, cancel := context.WithCancelCause(ctx)
	t := &tr{ctx: c, cancel: cancel}
	t.start(ts...)
	t.wg.Wait()
	return context.Cause(c)
}
func (s *srv) listen(ctx context.Context) error {
	ts := []func(context.Context) error{func(ctx context.Context) error { return s.local(ctx) }}
	if s.extra != nil {
		ts = append(ts, s.extra)
	}
	return runAll(ctx, ts...)
}
func (s *srv) local(ctx context.Context) error {
	l, err := net.Listen("unix", "x.sock")
	if err != nil {
		return err
	}
	defer l.Close()
	select {
	case s.up <- 1:
	case <-ctx.Done():
	}
	<-ctx.Done()
	return nil
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	wait := func() { <-ctx.Done() }
	hang := func() { <-never }
	easy := func() {}
	_, _, _ = wait, hang, easy
	c, cancel := context.WithCancelCause(ctx)
	defer cancel(nil)
	s := &srv{up: up}
	t := &tr{ctx: c, cancel: cancel}
	t.start(s.listen)
	select {
	case <-s.up:
	case <-c.Done():
	}
	t.wg.Wait()
}
