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
	c := make(chan int)
	close(c)
	ps := []*chan int{&c}
	<-ctx.Done()
	for _, p := range ps {
		*p = nil
	}
	<-c
}
