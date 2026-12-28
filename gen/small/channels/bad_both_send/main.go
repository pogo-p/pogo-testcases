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
	a, b := make(chan int), make(chan int)
	go func() { b <- 1; <-a }()
	a <- 1
	<-b
	<-ctx.Done()
}
