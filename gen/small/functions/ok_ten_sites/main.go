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
	d := make(chan int)
	close(d)
	mk := func(x chan int) func() { return func() { <-x } }
	fs := []func(){mk(d), mk(d), mk(d), mk(d), mk(d), mk(d), mk(d), mk(d), mk(d), mk(d)}
	<-ctx.Done()
	for _, f := range fs {
		f()
	}
}
