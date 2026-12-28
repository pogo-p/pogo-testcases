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
	ch := make(chan int)
	no := make(chan int)
	go func() {
		for _, f := range []func(){func() { <-no }, func() { ch <- 5 }} {
			f()
		}
	}()
	<-ctx.Done()
	<-ch
}
