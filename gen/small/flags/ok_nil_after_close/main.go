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
	c := make(chan int)
	d := c
	end := func() {
		mu.Lock()
		defer mu.Unlock()
		if c != nil {
			close(c)
			c = nil
		}
	}
	go func() { <-ctx.Done(); end() }()
	<-ctx.Done()
	end()
	<-d
}
