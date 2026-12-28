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
	a, b := make(chan int), make(chan int)
	go func() {
		for x := range a {
			b <- x
		}
		close(b)
	}()
	a <- 1
	<-b
	a <- 2
	<-b
	close(a)
	<-b
	<-ctx.Done()
}
