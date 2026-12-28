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
	put := func(n int) {
		if n == 5 {
			panic("x")
		}
		ch <- n
	}
	go func() {
		defer func() { _ = recover() }()
		for _, n := range []int{4, 5} {
			put(n)
		}
	}()
	<-ch
	<-ctx.Done()
	<-ch
}
