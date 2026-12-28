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
	g, gctx := errgroup.WithContext(ctx)
	in := make(chan int)
	g.Go(func() error {
		defer close(in)
		for i := 0; ; i++ {
			select {
			case in <- i:
			case <-gctx.Done():
				return nil
			}
		}
	})
	for range 2 {
		g.Go(func() error {
			for range in {
			}
			return nil
		})
	}
	g.Wait()
}
