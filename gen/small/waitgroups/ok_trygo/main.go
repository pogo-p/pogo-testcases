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
	ch := make(chan int)
	g.TryGo(func() error { <-ch; return nil })
	<-ctx.Done()
	close(ch)
	_ = g.Wait()
}
