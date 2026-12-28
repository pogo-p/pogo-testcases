// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type T struct{ f func() }
	a, b := &T{func() {}}, &T{func() { select {} }}
	for range 2 {
		p, q := a, b
		if len(os.Args) > 5 {
			p, q = b, a
		}
		*p = *q
		*q = *p
	}
	<-ctx.Done()
	a.f()
}
