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
		for i := range 2 {
			for j := range 2 {
				put(i + j)
			}
		}
	}()
	for range 4 {
		<-ch
	}
	<-ctx.Done()
}
