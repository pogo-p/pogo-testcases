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
	<-ctx.Done()
	context.Cause(cx{ctx})
	cx{ctx}.Value(1)
	<-cx{ctx}.Done()
}

type cx struct{ context.Context }

func (cx) Done() <-chan struct{} { return nil }
