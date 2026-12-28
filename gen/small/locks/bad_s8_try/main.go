// want: hangs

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
	s.TryAcquire(1)
	<-ctx.Done()
	if !s.TryAcquire(1) {
		select {}
	}
}
