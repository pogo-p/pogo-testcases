// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	poll := func(ctx context.Context) error { return ctx.Err() }
	for {
		if err := poll(ctx); err != nil {
			return
		}
		time.Sleep(time.Second)
	}
}
