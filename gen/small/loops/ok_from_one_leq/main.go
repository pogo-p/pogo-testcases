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
	put := func(n int) { ch <- n }
	go func() {
		for i := 1; i <= 3; i++ {
			put(i)
		}
	}()
	for range 3 {
		<-ch
	}
	<-ctx.Done()
}
