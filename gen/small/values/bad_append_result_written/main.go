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
	easy := func() {}
	a := append([]func(){easy, easy, easy}, easy)
	b := append(a, easy)
	b[0] = func() { select {} }
	<-ctx.Done()
	for _, f := range a {
		f()
	}
}
