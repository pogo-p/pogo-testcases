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
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	_ = ctx
	var a, b atomic.Bool
	da, db := make(chan int), make(chan int)
	go func() {
		defer close(da)
		<-ctx.Done()
		for !b.Load() {
			time.Sleep(1)
		}
	}()
	go func() { defer close(db); <-ctx.Done(); <-da }()
	<-db
	b.Store(true)
	a.Store(true)
	<-da
}
