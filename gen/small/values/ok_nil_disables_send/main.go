// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var out chan int
	snk := make(chan int, 1)
	if len(os.Args) < 5 {
		out = snk
	}
	select {
	case out <- 1:
	case <-ctx.Done():
	}
	<-ctx.Done()
}
