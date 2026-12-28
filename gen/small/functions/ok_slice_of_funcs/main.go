// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	fs := []func(){func() {}, func() { <-ctx.Done() }}
	<-ctx.Done()
	for _, f := range fs {
		f()
	}
}
