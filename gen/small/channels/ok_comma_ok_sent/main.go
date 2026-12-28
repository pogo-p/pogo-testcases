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
	c := make(chan int, 1)
	c <- 1
	close(c)
	if _, ok := <-c; !ok {
		select {}
	}
	<-ctx.Done()
}
