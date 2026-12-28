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
	idle := make(chan struct{})
	n.Add(1)
	done := func() {
		if n.Add(-1) == 0 {
			close(idle)
		}
	}
	for range 2 {
		n.Add(1)
		go func() { defer done(); <-ctx.Done() }()
	}
	<-ctx.Done()
	done()
	<-idle
}
