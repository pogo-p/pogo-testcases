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
	d := make(chan int)
	close(d)
	mk := func(x chan int) func() { return func() { <-x } }
	fs := []func(){mk(d), mk(d), mk(d), mk(d), mk(d), mk(d), mk(d), mk(d), mk(d), mk(c)}
	<-ctx.Done()
	for _, f := range fs {
		f()
	}
}
