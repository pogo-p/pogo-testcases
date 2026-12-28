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
	put := make(chan int)
	get := make(chan int)
	go func() {
		defer close(get)
		for x := range put {
			get <- x
		}
	}()
	go func() {
		for range 3 {
			put <- 1
		}
		<-ctx.Done()
	}()
	for range get {
	}
}
