// want: exits

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var n atomic.Int32
	for range 2 {
		n.Add(1)
		go func() { <-ctx.Done(); n.Add(-1) }()
	}
	for n.Load() > 0 {
		time.Sleep(time.Millisecond)
	}
}
