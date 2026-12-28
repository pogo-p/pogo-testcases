// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	t := time.NewTicker(10 * time.Millisecond)
	t.Stop()
	<-ctx.Done()
	<-t.C
}
