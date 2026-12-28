// want: exits

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var done atomic.Bool
	c := make(chan int)
	end := func() {
		if done.CompareAndSwap(false, true) {
			close(c)
		}
	}
	go func() { <-ctx.Done(); end() }()
	<-ctx.Done()
	end()
	<-c
}
