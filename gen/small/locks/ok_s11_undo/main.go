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
	s := semaphore.NewWeighted(2)
	s.Acquire(ctx, 1)
	if s.Acquire(ctx, 2) == nil {
		select {}
	}
	s.Acquire(context.Background(), 1)
}
