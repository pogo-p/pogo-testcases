// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 1)
	c <- 1
	<-ctx.Done()
	for range 2 {
		x, no := context.WithCancel(ctx)
		defer func() { no(); <-c; <-x.Done() }()
	}
}
