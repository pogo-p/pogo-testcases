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
	c := make(chan int, 5)
	<-ctx.Done()
	func() {
		for range 2 {
			defer func() { <-c; <-c; c <- 1; c <- 1 }()
			defer func() { c <- 1 }()
		}
	}()
}
