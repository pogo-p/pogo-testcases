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
	c := make(chan int)
	it := func(y func(int) bool) { y(1) }
	<-ctx.Done()
	for range it {
		defer func() { <-c }()
	}
}
