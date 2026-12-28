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
	}
	a, b := &q{}, &q{}
	c := make(chan int)
	end := func(x *q) {
		x.mu.Lock()
		if !x.closed {
			x.closed = true
			close(c)
		}
		x.mu.Unlock()
	}
	<-ctx.Done()
	end(a)
	end(b)
}
