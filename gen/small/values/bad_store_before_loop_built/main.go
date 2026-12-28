// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	type T struct{ f func() }
	var last *T
	easy := func() {}
	var wg sync.WaitGroup
	for range 2 {
		if last != nil {
			last.f = func() { select {} }
		}
		func() {
			for _, f := range []func(){easy} {
				if last == nil {
					last = &T{f}
				}
				wg.Go(easy)
			}
		}()
	}
	<-ctx.Done()
	last.f()
}
