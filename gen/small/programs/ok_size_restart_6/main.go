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
	var mu sync.Mutex
	var wg sync.WaitGroup
	stopLast := func() {}
	next := func() {
		mu.Lock()
		defer mu.Unlock()
		stopLast()
		wg.Wait()
		c, cancel := context.WithCancel(context.Background())
		stopLast = cancel
		wg.Go(func() { <-c.Done() })
	}
	next()
	next()
	next()
	next()
	next()
	next()
	<-ctx.Done()
	mu.Lock()
	defer mu.Unlock()
	stopLast()
	wg.Wait()
}
