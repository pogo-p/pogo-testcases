// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	sem := make(chan struct{}, 1)
	sem <- struct{}{}
	<-ctx.Done()
	sem <- struct{}{}
}
