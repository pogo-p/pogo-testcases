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
	cur, saved := func() {}, func() {}
	for _, f := range []func(){func() { select {} }, func() {}} {
		saved = wrap(cur)
		cur = f
	}
	<-ctx.Done()
	saved()
}
