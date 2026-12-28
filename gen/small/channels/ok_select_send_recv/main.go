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
	a, b := make(chan int), make(chan int)
	go func() { <-ctx.Done(); a <- 1 }()
	go func() { <-ctx.Done(); b <- 1 }()
	<-a
	<-b
}
