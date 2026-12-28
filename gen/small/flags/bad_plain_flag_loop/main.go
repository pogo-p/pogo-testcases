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
	stopped := false
	<-ctx.Done()
	for !stopped {
		time.Sleep(10 * time.Millisecond)
	}
}
