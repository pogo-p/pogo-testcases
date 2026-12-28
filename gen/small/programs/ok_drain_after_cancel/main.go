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
	out := make(chan int)
	go func() {
		defer close(out)
		for ctx.Err() == nil {
			out <- 1
		}
	}()
	for range out {
	}
}
