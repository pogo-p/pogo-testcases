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
	f := func() {}
	ps := map[string]*func(){"a": &f}
	<-ctx.Done()
	*ps["a"] = func() { select {} }
	f()
}
