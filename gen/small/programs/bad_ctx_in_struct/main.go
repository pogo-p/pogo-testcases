// want: hangs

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
	type job struct{ ctx context.Context }
	j := job{ctx: context.Background()}
	<-ctx.Done()
	<-j.ctx.Done()
}
