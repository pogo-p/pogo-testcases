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
	p := &T{func() {}}
	if len(os.Args) > 5 {
		p = &T{func() {}}
	}
	p.f = func() { select {} }
	<-ctx.Done()
	p.f()
}
