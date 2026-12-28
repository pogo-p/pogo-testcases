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
	done := false
	for !done {
		done = true
		c <- 1
	}
	<-ctx.Done()
}
