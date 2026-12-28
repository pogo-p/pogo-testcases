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
	type t struct{ a chan int }
	x := &t{a: make(chan int)}
	close(x.a)
	x.a = nil
	select {
	case <-x.a:
	case <-ctx.Done():
	}
}
