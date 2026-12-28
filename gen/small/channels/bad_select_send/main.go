// want: hangs, rarely

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 1)
	select {
	case c <- 1:
	case <-ctx.Done():
	}
	<-c
	<-ctx.Done()
}
