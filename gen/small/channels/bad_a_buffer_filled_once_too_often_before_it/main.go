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
	c := make(chan int, 2)
	for i := 0; ; i++ {
		c <- 1
		if i >= 2 {
			break
		}
	}
	<-c
	<-c
	<-ctx.Done()
}
