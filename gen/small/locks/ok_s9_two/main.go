// want: exits

package main

import (
	"context"
	"golang.org/x/sync/semaphore"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := semaphore.NewWeighted(2)
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() { s.Acquire(context.Background(), 2); s.Release(2) })
	}
	wg.Wait()
	<-ctx.Done()
}
