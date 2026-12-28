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
	first := true
	<-ctx.Done()
	for _, f := range []func(){func() {}, func() {}} {
		f()
		if !first {
			select {}
		}
		first = false
	}
}
