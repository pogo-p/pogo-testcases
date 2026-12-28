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
	<-ctx.Done()
	wg.Go(func() { mu.RLock(); time.Sleep(50 * time.Millisecond); mu.RLock(); mu.RUnlock(); mu.RUnlock() })
	wg.Go(func() { time.Sleep(20 * time.Millisecond); mu.Lock(); mu.Unlock() })
	wg.Wait()
}
