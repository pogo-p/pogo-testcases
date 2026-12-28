// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	for {
		if _, err := os.ReadFile("/nonexistent"); err == nil {
			break
		}
		time.Sleep(10 * time.Millisecond)
	}
}
