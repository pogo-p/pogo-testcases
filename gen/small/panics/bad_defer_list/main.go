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
	a, b := make(chan int), make(chan int)
	d := make(chan int)
	<-ctx.Done()
	func() {
		for _, c := range []chan int{a, b} {
			defer close(c)
		}
		go func() { <-d }()
	}()
	<-a
	<-b
	<-d
}
