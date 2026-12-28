// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type svc interface{ Run(context.Context) }
	var wg sync.WaitGroup
	for _, s := range []svc{good{}, good{}} {
		wg.Go(func() { s.Run(ctx) })
	}
	wg.Wait()
}

type good struct{}

func (good) Run(ctx context.Context) { <-ctx.Done() }

type bad struct{}

func (bad) Run(context.Context) { select {} }
