// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	_ = ctx
	c, cancel := context.WithCancel(context.Background())
	da, db := make(chan int), make(chan int)
	go func() { defer close(da); <-db }()
	go func() {
		defer close(db)
		for c.Err() == nil {
			time.Sleep(1)
		}
	}()
	<-ctx.Done()
	<-da
	cancel()
	<-db
}
