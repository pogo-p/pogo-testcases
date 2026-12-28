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
	for {
		if _, ok := <-d; !ok {
			break
		}
		c <- 1
	}
	<-ctx.Done()
}
