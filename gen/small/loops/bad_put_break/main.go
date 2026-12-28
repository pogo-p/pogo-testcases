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
	go func() {
		for _, n := range []int{4, 5, 6} {
			put(n)
			if n == 5 {
				break
			}
		}
	}()
	<-ch
	<-ch
	<-ctx.Done()
	<-ch
}
