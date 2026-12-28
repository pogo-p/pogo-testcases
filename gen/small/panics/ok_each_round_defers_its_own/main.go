// want: exits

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
	c := make(chan int, 2)
	c <- 1
	c <- 1
	<-ctx.Done()
	for range 2 {
		d := make(chan int, 1)
		d <- 1
		defer func() { <-c; <-d }()
	}
}
