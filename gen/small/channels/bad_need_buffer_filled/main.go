// want: hangs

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
	go func() {
		select {
		case c <- 1:
		default:
		}
	}()
	<-ctx.Done()
	c <- 2
}
