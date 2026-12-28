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
	type t struct{ a, b chan int }
	x := &t{a: make(chan int), b: make(chan int)}
	close(x.a)
	close(x.b)
	<-ctx.Done()
	x.a, x.b = nil, nil
	select {
	case <-x.a:
	case <-x.b:
	}
}
