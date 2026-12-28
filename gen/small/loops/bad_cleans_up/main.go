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
	for range one {
		c <- 1
		break
	}
	<-gone
	c <- 1
	<-ctx.Done()
}

var gone = make(chan int, 1)

func one(yield func() bool) { defer func() { gone <- 1 }(); yield() }
