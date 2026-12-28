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
	ch := make(chan int)
	get := func() int { return <-ch }
	go func() {
		for range 2 {
			ch <- 1
		}
	}()
	<-ctx.Done()
	for range 3 {
		get()
	}
}
