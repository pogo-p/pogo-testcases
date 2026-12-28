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
	res := make(chan int, 2)
	for range 2 {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range 2 {
		<-res
	}
}
