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
	type s struct{ f func() }
	x := &s{f: func() {}}
	if len(os.Args) > 0 {
		x.f = func() { select {} }
	}
	<-ctx.Done()
	x.f()
}
