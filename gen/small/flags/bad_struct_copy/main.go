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
	type q struct{ closed bool }
	a := q{}
	a.closed = os.Getpid() > 0
	b := a
	c := make(chan int)
	if !b.closed {
		close(c)
	}
	if os.Getpid() < 0 {
		b.closed = true
	}
	<-ctx.Done()
	<-c
}
