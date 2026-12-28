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
	var stopped atomic.Bool
	go func() { <-ctx.Done(); stopped.Store(true) }()
	for !stopped.Load() {
		time.Sleep(10 * time.Millisecond)
	}
}
