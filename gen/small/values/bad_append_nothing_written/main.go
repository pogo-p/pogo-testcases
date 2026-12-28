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
	var opts []func()
	easy := func() {}
	l := []func(){easy, easy}
	u := append(l, opts...)
	u[0] = func() { select {} }
	<-ctx.Done()
	for _, f := range l {
		f()
	}
}
