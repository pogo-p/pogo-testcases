// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	in := make(chan int, 1000)
	done := make(chan struct{})
	go func() {
		defer close(done)
		for range in {
		}
	}()
	for ctx.Err() == nil {
		in <- 1
	}
	close(in)
	<-done
}
