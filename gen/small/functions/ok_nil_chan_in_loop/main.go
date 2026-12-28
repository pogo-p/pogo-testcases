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
	var c chan int
	d := make(chan int, 1)
	for i := range 2 {
		if c != nil {
			<-c
		}
		if i == 0 {
			d <- 1
			c = d
		}
	}
	<-ctx.Done()
}
