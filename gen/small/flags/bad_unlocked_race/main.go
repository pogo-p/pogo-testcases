// want: crashes, rarely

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
		closed bool
		c      chan int
	}
	x := &q{c: make(chan int)}
	end := func() {
		if !x.closed {
			x.closed = true
			close(x.c)
		}
	}
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() { <-ctx.Done(); end() })
	}
	wg.Wait()
}
