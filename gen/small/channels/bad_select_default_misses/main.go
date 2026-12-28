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
	c := make(chan int)
	done := make(chan int)
	select {
	case c <- 1:
		close(done)
	default:
	}
	<-ctx.Done()
	<-done
}
