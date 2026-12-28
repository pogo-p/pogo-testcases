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
	c := make(chan int)
	close(c)
	select {
	case <-c:
	case <-ctx.Done():
		select {}
	}
	<-ctx.Done()
}
