// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 4)
	for range 2 {
		c <- 1
	}
	for range 2 {
		c <- 1
	}
	<-ctx.Done()
}
