// want: exits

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
	for ctx.Err() == nil {
		t := time.NewTimer(1)
		select {
		case <-t.C:
		case <-ctx.Done():
		}
		t.Stop()
	}
}
