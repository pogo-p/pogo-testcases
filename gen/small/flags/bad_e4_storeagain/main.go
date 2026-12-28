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
	var n atomic.Int64
	n.Store(1)
	c := make(chan int)
	n.Store(2)
	<-ctx.Done()
	if n.Add(-1) == 0 {
		close(c)
	}
	<-c
}
