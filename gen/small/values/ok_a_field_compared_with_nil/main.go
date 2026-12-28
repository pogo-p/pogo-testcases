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
	type t struct{ c chan int }
	x := &t{make(chan int)}
	close(x.c)
	<-ctx.Done()
	if few {
		x.c = nil
	}
	if c := x.c; c != nil {
		<-c
	}
}
