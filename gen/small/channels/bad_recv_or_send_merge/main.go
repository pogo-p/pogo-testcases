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
	var out chan int
	buf := []int{}
	in := make(chan int)
	snk := make(chan int)
	go func() { <-ctx.Done(); <-snk }()
	if len(buf) > 0 {
		out = snk
	}
	<-ctx.Done()
	select {
	case <-in:
	case out <- 1:
	}
}
