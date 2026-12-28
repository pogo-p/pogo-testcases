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
	var c chan int
	f := func() { _ = c }
	<-ctx.Done()
	for range 2 {
		c = make(chan int)
		defer close(c)
	}
	f()
}
