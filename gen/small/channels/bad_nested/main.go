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
	_ = ctx
	d := make(chan int)
	go func() {
		defer close(d)
		a, b := make(chan int), make(chan int)
		go func() { defer close(a); <-ctx.Done(); <-b }()
		go func() { defer close(b); <-ctx.Done(); <-a }()
		<-a
	}()
	<-d
}
