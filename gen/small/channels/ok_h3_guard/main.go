// want: exits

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
	type t struct{ c chan int }
	x := &t{c: make(chan int)}
	close(x.c)
	<-ctx.Done()
	if len(os.Args) > 5 {
		x.c = nil
	}
	if c := x.c; c != nil {
		<-c
	}
}
