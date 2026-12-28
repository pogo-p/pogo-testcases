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
	put := func(n int) {
		select {
		case ch <- n:
		case <-ctx.Done():
		}
	}
	go func() {
		for _, n := range []int{4, 5} {
			put(n)
		}
	}()
	select {
	case <-ch:
	case <-ctx.Done():
	}
	<-ctx.Done()
}
