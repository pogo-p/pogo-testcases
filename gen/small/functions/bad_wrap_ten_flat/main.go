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
	w := func(n func()) func() { return func() { n() } }
	f := w(w(w(w(w(w(w(w(w(w(func() { select {} }))))))))))
	<-ctx.Done()
	f()
}
