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
	wrap := func(n func()) func() { return func() { n() } }
	f := func() { select {} }
	for range 10 {
		g := f
		f = wrap(g)
	}
	<-ctx.Done()
	f()
}
