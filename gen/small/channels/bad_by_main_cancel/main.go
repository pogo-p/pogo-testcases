// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	_ = ctx
	c, cancel := context.WithCancel(context.Background())
	da, db := make(chan int), make(chan int)
	go func() { defer close(da); <-db }()
	go func() { defer close(db); <-c.Done() }()
	<-ctx.Done()
	<-da
	cancel()
	<-db
}
