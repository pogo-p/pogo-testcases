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
	c := make(chan int, 0)
	d := make(chan int)
	close(d)
	for range d {
		c <- 1
	}
	<-ctx.Done()
}
