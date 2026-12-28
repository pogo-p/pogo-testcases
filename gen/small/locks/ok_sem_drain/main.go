// want: exits

package main

import (
	"context"
	"golang.org/x/sync/semaphore"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	sem := semaphore.NewWeighted(2)
	if sem.Acquire(ctx, 1) != nil {
		return
	}
	go func() { <-ctx.Done(); sem.Release(1) }()
	<-ctx.Done()
	_ = sem.Acquire(context.Background(), 2)
}
