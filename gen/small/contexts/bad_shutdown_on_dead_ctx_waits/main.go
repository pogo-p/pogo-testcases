// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	done := make(chan int)
	go func() { <-ctx.Done(); <-done }()
	<-ctx.Done()
	done <- 1
	done <- 1
}
