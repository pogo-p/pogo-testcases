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
		for i := range 5 {
			put(i)
		}
	}()
	<-ctx.Done()
	for range 6 {
		<-ch
	}
}
