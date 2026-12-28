// want: hangs, rarely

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
	var mu sync.RWMutex
	var wg sync.WaitGroup
	wg.Go(func() { <-ctx.Done(); mu.RLock(); mu.RLock(); mu.RUnlock(); mu.RUnlock() })
	wg.Go(func() { <-ctx.Done(); mu.Lock(); mu.Unlock() })
	wg.Wait()
}
