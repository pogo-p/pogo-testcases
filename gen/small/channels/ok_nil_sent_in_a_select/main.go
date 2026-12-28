// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func give(c chan int) { c <- 8 }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan error, 1)
	select {
	case c <- nil:
	default:
	}
	if err := <-c; err != nil {
		select {}
	}
	<-ctx.Done()
}
