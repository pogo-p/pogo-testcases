// want: exits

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
	type q struct {
		mu     sync.Mutex
		closed bool
		c      chan int
	}
	x := &q{c: make(chan int)}
	is := func() bool { x.mu.Lock(); defer x.mu.Unlock(); return x.closed }
	go func() {
		for !is() {
			time.Sleep(time.Millisecond)
		}
		close(x.c)
	}()
	<-ctx.Done()
	x.mu.Lock()
	x.closed = true
	x.mu.Unlock()
	<-x.c
}
