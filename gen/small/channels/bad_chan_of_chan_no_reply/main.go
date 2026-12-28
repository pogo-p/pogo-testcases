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
	reqs := make(chan chan int)
	go func() {
		for r := range reqs {
			_ = r
		}
	}()
	<-ctx.Done()
	r := make(chan int)
	reqs <- r
	<-r
}
