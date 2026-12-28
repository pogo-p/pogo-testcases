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
	a, b := make(chan int), make(chan int)
	close(b)
	<-ctx.Done()
	var prev chan int
	for _, c := range []chan int{a, b} {
		if prev != nil {
			<-prev
		}
		prev = c
	}
}
