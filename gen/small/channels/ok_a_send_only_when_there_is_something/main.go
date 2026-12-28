// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var out chan int
	c := make(chan int, 1)
	if few {
		out = c
	}
	select {
	case out <- 1:
	case <-ctx.Done():
	}
	<-ctx.Done()
}
