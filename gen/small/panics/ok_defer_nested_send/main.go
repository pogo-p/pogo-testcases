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
	<-ctx.Done()
	for range 2 {
		c := make(chan int, 2)
		for range 2 {
			defer func() { c <- 1 }()
		}
	}
}
