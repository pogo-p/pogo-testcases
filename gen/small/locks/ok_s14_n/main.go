// want: exits

package main

import (
	"context"
	"golang.org/x/sync/semaphore"
	"os/signal"
	"runtime"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	n := int64(runtime.NumCPU())
	s := semaphore.NewWeighted(n)
	if s.Acquire(ctx, 1) != nil {
		return
	}
	s.Release(1)
	<-ctx.Done()
	s.Acquire(context.Background(), n)
}
