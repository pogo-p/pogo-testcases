// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type t struct{ in struct{ c chan int } }
	x := &t{in: struct{ c chan int }{make(chan int)}}
	go func() { <-ctx.Done(); close(x.in.c) }()
	<-ctx.Done()
	if x.in.c != nil {
		<-x.in.c
	}
}
