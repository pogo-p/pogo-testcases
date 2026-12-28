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
	a := make(chan int)
	in := a
	close(a)
	<-ctx.Done()
	for {
		select {
		case _, ok := <-in:
			if !ok {
				in = nil
			}
		}
	}
}
