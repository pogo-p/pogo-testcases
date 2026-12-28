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
	c := make(chan int, 3)
	d := make(chan int)
	go func() {
		defer close(d)
		for range 3 {
			d <- 1
		}
	}()
	for range d {
		c <- 1
	}
	<-ctx.Done()
}
