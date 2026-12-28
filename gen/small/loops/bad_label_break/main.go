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
outer:
	for range 3 {
		for range 3 {
			c <- 1
			break outer
		}
	}
	<-ctx.Done()
}
