// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

type svc interface{ Run(context.Context) }

type good struct{}

func (good) Run(ctx context.Context) { <-ctx.Done() }

type unused struct{}

func (unused) Run(context.Context) { select {} }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	for _, s := range []svc{good{}, good{}} {
		wg.Go(func() { s.Run(ctx) })
	}
	wg.Wait()
}
