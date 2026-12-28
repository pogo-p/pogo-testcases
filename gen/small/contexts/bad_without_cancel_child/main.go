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
	c, cancel := context.WithCancel(context.WithoutCancel(ctx))
	defer cancel()
	<-ctx.Done()
	<-c.Done()
}
