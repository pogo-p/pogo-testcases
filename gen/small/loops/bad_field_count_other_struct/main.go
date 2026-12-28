// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type cfg struct{ workers int }
	c, d := &cfg{workers: len(os.Args) + 1}, &cfg{workers: 9}
	res := make(chan int)
	for range c.workers {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	for range d.workers {
		<-res
	}
}
