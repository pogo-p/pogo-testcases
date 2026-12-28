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
	if few {
		x.c = nil
	}
	select {
	case <-x.c:
	case <-ctx.Done():
	}
}
