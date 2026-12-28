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
	done := false
	go func() { <-ctx.Done(); mu.Lock(); done = true; mu.Unlock(); c.Broadcast() }()
	mu.Lock()
	for !done {
		c.Wait()
	}
	mu.Unlock()
}
