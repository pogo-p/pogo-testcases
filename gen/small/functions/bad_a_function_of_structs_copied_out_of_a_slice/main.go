// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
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
