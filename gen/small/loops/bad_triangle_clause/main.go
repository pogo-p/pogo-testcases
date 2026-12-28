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
	c := make(chan int, 2)
	for i := 0; i < 2; i++ {
		for j := 0; j <= i; j++ {
			c <- 1
		}
	}
	<-ctx.Done()
}
