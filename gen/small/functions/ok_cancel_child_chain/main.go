// want: exits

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
	a, x := context.WithCancel(context.Background())
	b, y := context.WithCancel(a)
	defer y()
	d := make(chan int)
	go func() { <-b.Done(); close(d) }()
	<-ctx.Done()
	x()
	<-d
}
