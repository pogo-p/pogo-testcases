// want: exits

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
	g, gctx := errgroup.WithContext(context.Background())
	g.Go(func() error { return errors.New("x") })
	<-gctx.Done()
	_ = g.Wait()
}
