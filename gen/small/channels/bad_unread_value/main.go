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
	f := func(ctx context.Context) error {
		if ctx.Value("x") != nil {
			return ctx.Err()
		}
		return nil
	}
	for {
		if err := f(ctx); err != nil {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
