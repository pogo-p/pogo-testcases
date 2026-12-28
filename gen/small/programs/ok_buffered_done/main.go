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
	done := make(chan int, 1)
	go func() { <-ctx.Done(); done <- 1 }()
	<-ctx.Done()
	<-done
}
