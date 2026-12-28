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
	c := make(chan int, 1)
	d := make(chan int, 2)
	d <- 1
	d <- 1
	for range d {
		c <- 1
		break
	}
	<-ctx.Done()
}
