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
	ls := []func(){func() { <-ctx.Done() }, func() { <-ctx.Done() }}
	for i, f := range ls {
		if i+1 < len(ls) {
			f()
		} else {
			select {}
		}
	}
}
