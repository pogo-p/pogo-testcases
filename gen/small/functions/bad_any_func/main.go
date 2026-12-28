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
	var x any = func() { select {} }
	<-ctx.Done()
	if f, ok := x.(func()); ok {
		f()
	}
}
