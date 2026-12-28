// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var mu sync.RWMutex
	var wg sync.WaitGroup
	wg.Go(func() {
		<-ctx.Done()
		mu.RLock()
		time.Sleep(50 * time.Millisecond)
		mu.RLock()
		mu.RUnlock()
		mu.RUnlock()
	})
	wg.Go(func() { <-ctx.Done(); time.Sleep(20 * time.Millisecond); mu.Lock(); mu.Unlock() })
	wg.Wait()
}
