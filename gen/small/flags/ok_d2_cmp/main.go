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
	var n atomic.Int64
	n.Store(5)
	n.Add(-2)
	c := make(chan int)
	if n.Load() >= 4 {
		<-c
	}
	if n.Load() <= 2 {
		<-c
	}
	if n.Load() != 3 {
		<-c
	}
	if n.Load() > 3 {
		<-c
	}
	if n.Load() < 3 {
		<-c
	}
	<-ctx.Done()
}
