// want: hangs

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
	var mu sync.Mutex
	c := sync.NewCond(&mu)
	closed := false
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() {
			mu.Lock()
			defer mu.Unlock()
			for !closed {
				c.Wait()
			}
		})
	}
	<-ctx.Done()
	mu.Lock()
	closed = true
	mu.Unlock()
	c.Signal()
	wg.Wait()
}
