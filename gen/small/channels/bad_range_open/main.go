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
	c := make(chan int)
	go func() { c <- 1; c <- 2 }()
	for range c {
	}
	<-ctx.Done()
}
