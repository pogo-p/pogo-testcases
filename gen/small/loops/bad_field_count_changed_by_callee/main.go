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
	c := &cfg{workers: len(os.Args) + 1}
	res := make(chan int)
	more := func(p *int) { *p++ }
	for range c.workers {
		go func() { <-ctx.Done(); res <- 1 }()
	}
	more(&c.workers)
	for range c.workers {
		<-res
	}
}
