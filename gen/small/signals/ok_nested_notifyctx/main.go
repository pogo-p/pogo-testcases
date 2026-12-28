// want: exits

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
	c2, s2 := signal.NotifyContext(ctx, syscall.SIGTERM)
	defer s2()
	<-c2.Done()
	<-ctx.Done()
}
