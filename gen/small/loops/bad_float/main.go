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
	for x := 0.0; x < 1.5; x += 0.5 {
		c <- 1
	}
	<-ctx.Done()
}
