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
	res := make(chan int, 4)
	for range 4 {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range 4 {
		<-res
	}
}
