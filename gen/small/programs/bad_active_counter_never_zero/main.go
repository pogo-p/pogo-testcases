// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync/atomic"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var active atomic.Int64
	active.Add(1)
	go func() {
		if _, err := os.ReadFile("/nonexistent"); err != nil {
			return
		}
		active.Add(-1)
	}()
	<-ctx.Done()
	for active.Load() > 0 {
		time.Sleep(10 * time.Millisecond)
	}
}
