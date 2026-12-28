// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	mu := make(chan int, 1)
	mu <- 1
	<-mu
	mu <- 1
	<-ctx.Done()
	<-mu
}
