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
	type T struct{ f func() }
	var last *T
	easy := func() {}
	for _, f := range []func(){easy, easy} {
		last = &T{f}
		f()
	}
	last.f = func() { select {} }
	<-ctx.Done()
	last.f()
}
