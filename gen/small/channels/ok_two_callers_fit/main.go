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
	c := make(chan int, 18)
	fill := func(n int) {
		for range n {
			c <- 1
		}
	}
	fill(9)
	fill(9)
	<-ctx.Done()
}
