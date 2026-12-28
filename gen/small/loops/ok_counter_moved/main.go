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
	ch := make(chan int, 4)
	put := func(n int) { ch <- n }
	for i := 0; i < 4; i++ {
		put(i)
		i++
	}
	<-ch
	<-ch
	<-ctx.Done()
}
