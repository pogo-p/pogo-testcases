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
	c := make(chan int, 2)
	c <- 1
	c <- 2
	if a, b := <-c, <-c; a > b {
		select {}
	}
	<-ctx.Done()
}
