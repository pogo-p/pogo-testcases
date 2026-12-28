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
	put := func(n int) { ch <- n }
	via := func(n int) { put(n) }
	go func() {
		for _, n := range []int{4, 5} {
			via(n)
		}
	}()
	<-ch
	<-ch
	<-ctx.Done()
	<-ch
}
