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
	a, b := make(chan int, 1), make(chan int, 1)
	a <- 1
	b <- 1
	for range 2 {
		select {
		case <-a:
		case <-b:
		}
	}
	<-ctx.Done()
}
