// want: exits

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
)

func give(c chan int) { c <- 8 }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c, no := context.WithCancelCause(ctx)
	no(errors.New("x"))
	<-c.Done()
	if context.Cause(c) == nil {
		select {}
	}
	<-ctx.Done()
}
