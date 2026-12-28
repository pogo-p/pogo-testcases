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
	for i, f := range []func(){func() { <-ctx.Done() }, func() {}} {
		if i == 2 {
			select {}
		}
		f()
	}
}
