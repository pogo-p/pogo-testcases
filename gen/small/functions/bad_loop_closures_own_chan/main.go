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
	var fs []func()
	for range 3 {
		c := make(chan int)
		fs = append(fs, func() { <-c })
	}
	<-ctx.Done()
	for _, f := range fs {
		f()
	}
}
