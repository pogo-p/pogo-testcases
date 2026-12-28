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
	sem := make(chan int, 5)
	res := make(chan int, 100)
	for range 10 {
		sem <- 1
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range 10 {
		<-res
	}
}
