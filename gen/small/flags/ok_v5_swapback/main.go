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
	var on atomic.Bool
	c := make(chan int, 1)
	on.Store(true)
	if !on.Swap(false) {
		c <- 1
		c <- 1
	}
	if on.CompareAndSwap(true, false) {
		c <- 1
		c <- 1
	}
	if on.Load() {
		c <- 1
		c <- 1
	}
	<-ctx.Done()
}
