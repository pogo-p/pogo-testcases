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
	close(c)
	set := func(p *chan int) { *p = nil }
	<-ctx.Done()
	set(&c)
	<-c
}
