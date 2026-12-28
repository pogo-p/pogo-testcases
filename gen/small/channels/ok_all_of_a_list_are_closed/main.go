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
	a, z := make(chan int), make(chan int)
	close(z)
	close(a)
	<-ctx.Done()
	for _, c := range []chan int{a, z} {
		defer func() { <-c }()
	}
}
