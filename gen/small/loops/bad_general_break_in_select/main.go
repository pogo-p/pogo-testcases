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
	for {
		select {
		case <-ctx.Done():
			break
		case <-time.After(20 * time.Millisecond):
		}
	}
}
