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
	res := make(chan int, 5)
	for range 5 {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range 6 {
		<-res
	}
}
