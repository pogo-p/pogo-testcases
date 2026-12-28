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
	wrap := func(n h) h { return func() { n() } }
	f := wrap(wrap(func() { select {} }))
	<-ctx.Done()
	f()
}
