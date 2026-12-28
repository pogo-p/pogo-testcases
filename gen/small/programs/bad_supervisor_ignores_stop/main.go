// want: hangs

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	run := func(ctx context.Context) error {
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(30 * time.Millisecond):
			return errors.New("lost")
		}
	}
	for {
		if err := run(ctx); err == nil {
			return
		}
		time.Sleep(10 * time.Millisecond)
	}
}
