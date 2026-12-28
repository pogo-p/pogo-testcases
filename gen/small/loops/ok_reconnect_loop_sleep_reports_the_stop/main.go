// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func sleep(ctx context.Context) bool {
	select {
	case <-ctx.Done():
		return false
	case <-time.After(time.Second):
		return true
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	for {
		cctx, cancel := context.WithCancel(ctx)
		done := make(chan struct{})
		go func() { defer close(done); <-cctx.Done() }()
		cancel()
		<-done
		if !sleep(ctx) {
			return
		}
	}
}
