// want: hangs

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
	x := &t{}
	p := func(p *struct{ c chan int }) { p.c = make(chan int) }
	p(&x.in)
	<-ctx.Done()
	if x.in.c != nil {
		<-x.in.c
	}
}
