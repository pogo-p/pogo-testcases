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
	type ev struct{ f func() }
	evs := []ev{{func() {}}, {func() { select {} }}}
	each := func(xs []ev, g func(ev)) {
		for _, x := range xs {
			g(x)
		}
	}
	<-ctx.Done()
	each(evs, func(e ev) { e.f() })
}
