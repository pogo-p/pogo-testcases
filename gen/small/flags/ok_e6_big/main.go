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
	n.Store(1000)
	c := make(chan int, 1)
	if n.Add(-1) == 0 {
		<-c
	}
	<-ctx.Done()
}
