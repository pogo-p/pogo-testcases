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
	poll := func(ctx context.Context) error { return ctx.Err() }
	for {
		if err := poll(ctx); err != nil {
			return
		}
		time.Sleep(10 * time.Millisecond)
	}
}
