// want: hangs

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
	close(d)
loop:
	for {
		select {
		case _, ok := <-d:
			if !ok {
				break loop
			}
			c <- 1
		}
	}
	<-ctx.Done()
}
