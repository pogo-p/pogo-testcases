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
	c1, c2, c3, c4 := make(chan int), make(chan int), make(chan int), make(chan int)
	for {
		select {
		case <-c1:
			c1 = nil
		case <-c2:
			c2 = nil
		case <-c3:
			c3 = nil
		case <-c4:
			c4 = nil
		case <-ctx.Done():
			return
		}
	}
}
