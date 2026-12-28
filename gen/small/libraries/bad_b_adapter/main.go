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
	wrap := func(f func()) func() { return func() { f() } }
	m := map[string]func(){"a": func() { select {} }}
	<-ctx.Done()
	wrap(m["a"])()
}
