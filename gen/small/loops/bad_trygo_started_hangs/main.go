// want: hangs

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
	if g.TryGo(func() error { return nil }) {
		<-ctx.Done()
		select {}
	}
}
