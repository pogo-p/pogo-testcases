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
	type q struct{ closed bool }
	x := &q{}
	x.closed = true
	x.closed = false
	c := make(chan int)
	if x.closed {
		close(c)
	}
	<-ctx.Done()
	<-c
}
