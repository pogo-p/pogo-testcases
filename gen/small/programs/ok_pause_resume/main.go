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
	c := sync.NewCond(&mu)
	paused, closed := true, false
	d := make(chan int)
	go func() {
		defer close(d)
		mu.Lock()
		defer mu.Unlock()
		for paused && !closed {
			c.Wait()
		}
	}()
	<-ctx.Done()
	mu.Lock()
	closed = true
	mu.Unlock()
	c.Broadcast()
	<-d
}
