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
	sem := make(chan int, 4)
	go func() { sem <- 1; <-ctx.Done(); <-sem }()
	<-ctx.Done()
	for range cap(sem) {
		sem <- 1
	}
}
