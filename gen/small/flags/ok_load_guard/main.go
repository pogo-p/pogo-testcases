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
	c := make(chan int)
	go func() {
		for !stopped.Load() {
			time.Sleep(time.Millisecond)
		}
		close(c)
	}()
	<-ctx.Done()
	stopped.Store(true)
	<-c
}
