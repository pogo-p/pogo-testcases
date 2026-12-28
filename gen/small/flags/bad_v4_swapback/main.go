// want: hangs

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
	on.Swap(false)
	if on.CompareAndSwap(false, true) {
		c <- 1
	}
	if on.CompareAndSwap(true, false) {
		c <- 1
	}
	<-ctx.Done()
}
