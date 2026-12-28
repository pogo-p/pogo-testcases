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
	type t struct{ c chan int }
	x := &t{c: make(chan int)}
	close(x.c)
	<-ctx.Done()
	x.c = nil
	<-x.c
}
