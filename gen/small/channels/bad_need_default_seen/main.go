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
	go func() { c <- 1 }()
	<-ctx.Done()
	select {
	case <-c:
		select {}
	default:
	}
}
