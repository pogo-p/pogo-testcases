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
	for i, j := 0, 3; i < j; i, j = i+1, j-1 {
		c <- 1
	}
	<-ctx.Done()
}
