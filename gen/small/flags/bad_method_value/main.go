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
	var was atomic.Bool
	c := make(chan int)
	set := was.Store
	set(true)
	if !was.Load() {
		close(c)
	}
	<-ctx.Done()
	<-c
}
