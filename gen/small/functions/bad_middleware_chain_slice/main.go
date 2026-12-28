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
	type h func()
	mws := []func(h) h{func(n h) h { return func() { n() } }, func(n h) h { return func() { n() } }}
	f := h(func() { select {} })
	for _, m := range mws {
		f = m(f)
	}
	<-ctx.Done()
	f()
}
