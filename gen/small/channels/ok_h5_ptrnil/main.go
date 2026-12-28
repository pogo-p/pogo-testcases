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
	get := func() *t {
		if len(os.Args) > 5 {
			return nil
		}
		return &t{c: make(chan int)}
	}
	x := get()
	close(x.c)
	<-ctx.Done()
	<-x.c
}
