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
	type w struct{ c chan int }
	x := w{make(chan int)}
	f := func() { <-x.c }
	run := func(g func()) { g() }
	<-ctx.Done()
	run(f)
}
