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
	g := func(ctx context.Context) error { return nil }
	f := func(ctx context.Context) error { return g(ctx) }
	for {
		if err := f(ctx); err != nil {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
