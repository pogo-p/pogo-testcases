// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var a chan int
	b := make(chan int, 1)
	b <- 1
	select {
	case <-a:
		select {}
	case <-b:
	}
	<-ctx.Done()
}
