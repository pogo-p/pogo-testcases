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
	<-ctx.Done()
	for d := time.Millisecond; d < 20*time.Millisecond; d = min(2*d, time.Second) {
		time.Sleep(d)
	}
}
