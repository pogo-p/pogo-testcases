// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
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
	<-ch
	<-ctx.Done()
	time.Sleep(20 * time.Millisecond)
	<-ch
}
