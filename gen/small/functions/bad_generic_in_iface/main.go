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
	<-ctx.Done()
	for _, r := range []runner{&q[int]{ch: make(chan int)}, &q[string]{ch: make(chan string)}} {
		r.run()
	}
}

type runner interface{ run() }
type q[T any] struct{ ch chan T }

func (x *q[T]) run() {
	<-x.ch
}
