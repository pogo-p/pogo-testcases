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
	c := make(chan int, 0)
loop:
	for {
		select {
		case <-c:
			break loop
		default:
			c <- 1
		}
	}
	c <- 1
	<-ctx.Done()
}
