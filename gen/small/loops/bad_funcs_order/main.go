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
	a := make(chan int)
	b := make(chan int)
	go func() {
		for _, f := range []func(){func() { a <- 4 }, func() { b <- 5 }} {
			f()
		}
	}()
	<-ctx.Done()
	<-b
	<-a
}
