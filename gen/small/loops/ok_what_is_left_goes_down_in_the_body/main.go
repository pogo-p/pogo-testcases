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
	c := make(chan int, 4)
	go func() { c <- 1; c <- 1 }()
	left := 2
	for left > 0 {
		<-c
		left--
	}
	<-ctx.Done()
}
