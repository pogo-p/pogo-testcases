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
	t := time.NewTicker(time.Hour)
	fs := []func(){t.Stop}
	<-ctx.Done()
	for _, f := range fs {
		f()
	}
}
