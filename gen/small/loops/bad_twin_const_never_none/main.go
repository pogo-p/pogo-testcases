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
	d := make(chan int)
	for range 10 {
		go func() { <-d }()
	}
	for range 10 {
		d <- 1
	}
	<-ctx.Done()
	select {}
}
