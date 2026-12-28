// want: hangs, rarely

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work reads twice; a writer in between stops the second.
func work(ctx context.Context, mu *sync.RWMutex) {
	<-ctx.Done()
	mu.RLock()
	mu.RLock()
	mu.RUnlock()
	mu.RUnlock()
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	var mu sync.RWMutex
	wg.Go(func() { work(ctx, &mu) })
	<-ctx.Done()
	mu.Lock()
	mu.Unlock()
}
