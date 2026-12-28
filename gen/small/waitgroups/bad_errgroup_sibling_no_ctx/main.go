// want: hangs

package main

import (
	"context"
	"errors"
	"golang.org/x/sync/errgroup"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	g, _ := errgroup.WithContext(context.Background())
	g.Go(func() error { <-ctx.Done(); return errors.New("x") })
	g.Go(func() error { select {} })
	_ = g.Wait()
}
