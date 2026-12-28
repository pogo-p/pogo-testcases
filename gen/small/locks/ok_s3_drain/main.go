// want: exits

package main

import (
	"context"
	"golang.org/x/sync/semaphore"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := semaphore.NewWeighted(3)
	for range 5 {
		if err := s.Acquire(ctx, 1); err != nil {
			break
		}
		go func() { defer s.Release(1); time.Sleep(time.Millisecond) }()
	}
	<-ctx.Done()
	s.Acquire(context.Background(), 3)
}
