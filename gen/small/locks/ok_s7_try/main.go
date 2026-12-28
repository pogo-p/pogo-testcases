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
	s := semaphore.NewWeighted(1)
	if !s.TryAcquire(1) {
		select {}
	}
	if s.TryAcquire(1) {
		select {}
	}
	<-ctx.Done()
	s.Release(1)
}
