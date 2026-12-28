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
	g := new(errgroup.Group)
	g.SetLimit(1)
	g.Go(func() error { <-ctx.Done(); return nil })
	g.Go(func() error { return nil })
	_ = g.Wait()
}
