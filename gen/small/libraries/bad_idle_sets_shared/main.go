// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

type s struct {
	c      chan int
	closed int
}

func (x *s) mark() int { x.closed++; return x.closed }
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	x := &s{c: make(chan int)}
	x.mark()
	<-ctx.Done()
	if x.closed > 0 {
		<-x.c
	}
}
