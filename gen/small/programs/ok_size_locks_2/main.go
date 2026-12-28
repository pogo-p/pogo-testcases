// want: exits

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
	var wg sync.WaitGroup
	var mu sync.Mutex
	for range 2 {
		wg.Go(func() { <-ctx.Done(); mu.Lock(); defer mu.Unlock() })
	}
	wg.Wait()
}
