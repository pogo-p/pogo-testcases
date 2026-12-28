// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 9)
	for i := uint8(3); i >= 0; i-- {
		c <- 1
	}
	<-ctx.Done()
}
