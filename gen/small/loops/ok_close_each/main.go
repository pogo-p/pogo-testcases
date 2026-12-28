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
	a := make(chan int)
	b := make(chan int)
	fin := func(c chan int) { close(c) }
	<-ctx.Done()
	for _, c := range []chan int{a, b} {
		fin(c)
	}
	<-a
	<-b
}
