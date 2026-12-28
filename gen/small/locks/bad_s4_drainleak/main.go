// want: hangs

package main

import (
	"context"
	"golang.org/x/sync/semaphore"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := semaphore.NewWeighted(3)
	for range 2 {
		if err := s.Acquire(ctx, 1); err != nil {
			return
		}
		go func() {
			if len(os.Args) > 5 {
				s.Release(1)
			}
		}()
	}
	<-ctx.Done()
	s.Acquire(context.Background(), 3)
}
