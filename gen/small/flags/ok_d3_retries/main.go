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
	fails := 0
	for {
		if err := dial(ctx); err != nil {
			fails++
			if fails > 3 {
				return
			}
		} else {
			fails = 0
		}
		if ctx.Err() != nil {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
func dial(ctx context.Context) error { return ctx.Err() }
func init() {
}
