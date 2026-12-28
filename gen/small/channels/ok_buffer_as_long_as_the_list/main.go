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
	in := os.Args
	c := make(chan int, len(in))
	for range in {
		go func() { c <- 1 }()
	}
	<-ctx.Done()
}
