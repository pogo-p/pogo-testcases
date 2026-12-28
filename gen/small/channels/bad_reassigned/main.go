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
	old := c
	c = make(chan int, 1)
	c <- 1
	<-ctx.Done()
	<-old
}
