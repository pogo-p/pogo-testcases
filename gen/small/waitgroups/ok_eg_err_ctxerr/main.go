// want: exits

package main

import (
	"context"
	"golang.org/x/sync/errgroup"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	g, gctx := errgroup.WithContext(context.Background())
	g.Go(func() error { <-ctx.Done(); return ctx.Err() })
	<-gctx.Done()
	_ = g.Wait()
}
