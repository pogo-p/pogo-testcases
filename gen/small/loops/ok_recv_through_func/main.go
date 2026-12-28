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
	ch := make(chan int)
	get := func() int { return <-ch }
	go func() {
		for range 3 {
			ch <- 1
		}
	}()
	for range 3 {
		get()
	}
	<-ctx.Done()
}
