// want: exits

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c, cancel := context.WithCancelCause(ctx)
	cancel(errors.New("x"))
	<-c.Done()
	if context.Cause(c) == nil {
		select {}
	}
	<-ctx.Done()
}
