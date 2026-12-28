// want: hangs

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
	var up atomic.Bool
	c := make(chan int)
	go func() { <-c; up.Store(true) }()
	<-ctx.Done()
	t := time.NewTicker(time.Millisecond)
	for range t.C {
		if up.Load() {
			return
		}
	}
}
