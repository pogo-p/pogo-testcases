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
	go func() { defer close(a); a <- 1 }()
	go func() {
		defer close(b)
		for x := range a {
			b <- x
		}
	}()
	for range b {
	}
	<-ctx.Done()
}
