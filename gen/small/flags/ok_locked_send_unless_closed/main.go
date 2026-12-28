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
	type q struct {
		mu     sync.Mutex
		closed bool
		c      chan int
	}
	x := &q{c: make(chan int, 1)}
	go func() {
		x.mu.Lock()
		defer x.mu.Unlock()
		if x.closed {
			return
		}
		select {
		case x.c <- 1:
		default:
		}
	}()
	<-ctx.Done()
	x.mu.Lock()
	x.closed = true
	close(x.c)
	x.mu.Unlock()
}
