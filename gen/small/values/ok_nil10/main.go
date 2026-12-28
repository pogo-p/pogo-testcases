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
	c1, c2, c3, c4, c5, c6, c7, c8, c9, c10 := make(chan int), make(chan int), make(chan int), make(chan int), make(chan int), make(chan int), make(chan int), make(chan int), make(chan int), make(chan int)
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
		case <-c5:
			c5 = nil
		case <-c6:
			c6 = nil
		case <-c7:
			c7 = nil
		case <-c8:
			c8 = nil
		case <-c9:
			c9 = nil
		case <-c10:
			c10 = nil
		case <-ctx.Done():
			return
		}
	}
}
