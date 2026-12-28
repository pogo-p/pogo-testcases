// want: crashes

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
	x := &q{c: make(chan int)}
	end := func() {
		x.mu.Lock()
		if !x.closed {
			x.closed = true
			close(x.c)
		}
		x.mu.Unlock()
	}
	<-ctx.Done()
	end()
	x.mu.Lock()
	x.closed = false
	x.mu.Unlock()
	end()
}
