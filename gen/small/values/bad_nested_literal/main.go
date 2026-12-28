// want: hangs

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

type ep struct{ c chan int }

func (e *ep) listen(ctx context.Context) {
	runAll(ctx, func(ctx context.Context) { <-ctx.Done() }, func(ctx context.Context) { <-e.c })
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	e := &ep{c: make(chan int)}
	runAll(ctx, e.listen)
}
