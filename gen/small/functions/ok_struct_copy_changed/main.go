// want: exits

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
	type s struct{ f func() }
	a := s{func() {}}
	b := a
	b.f = func() { select {} }
	<-ctx.Done()
	a.f()
	_ = b
}
