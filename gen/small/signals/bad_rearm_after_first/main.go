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
	<-ctx.Done()
	stop()
	c2, s2 := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer s2()
	<-c2.Done()
}
