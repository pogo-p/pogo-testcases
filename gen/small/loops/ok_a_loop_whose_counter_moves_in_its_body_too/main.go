// want: exits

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
	c := make(chan int, 4)
	for i := 0; i < 4; i++ {
		c <- 1
		i++
	}
	<-c
	<-c
	<-ctx.Done()
}
