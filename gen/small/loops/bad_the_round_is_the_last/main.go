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
	fs := []func(){func() { <-ctx.Done() }, func() {}}
	for i, f := range fs {
		if i == len(fs)-1 {
			select {}
		}
		f()
	}
}
