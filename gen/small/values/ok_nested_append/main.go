// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

type tr struct {
	wg  sync.WaitGroup
	ctx context.Context
}

func (t *tr) start(ts ...func(context.Context)) {
	for _, f := range ts {
		t.wg.Go(func() { f(t.ctx) })
	}
}
func runAll(ctx context.Context, ts ...func(context.Context)) {
	t := &tr{ctx: ctx}
	t.start(ts...)
	t.wg.Wait()
}

type ep struct {
	more func(context.Context)
	c    chan int
}

func (e *ep) listen(ctx context.Context) {
	ts := []func(context.Context){func(ctx context.Context) { <-ctx.Done() }}
	if e.more != nil {
		ts = append(ts, e.more)
	}
	ts = append(ts, func(ctx context.Context) { <-ctx.Done() })
	runAll(ctx, ts...)
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	e := &ep{c: make(chan int)}
	runAll(ctx, e.listen)
}
