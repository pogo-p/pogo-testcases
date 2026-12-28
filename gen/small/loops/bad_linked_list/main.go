// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 2)
	for n := (&node{&node{&node{nil}}}); n != nil; n = n.next {
		c <- 1
	}
	<-ctx.Done()
}

type node struct{ next *node }
