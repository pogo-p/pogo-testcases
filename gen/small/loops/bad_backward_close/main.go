// want: hangs

package main

import (
	"context"
	"os/signal"
	"slices"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := []func(){func() {}, func() { select {} }}
	<-ctx.Done()
	for _, f := range slices.Backward(s) {
		f()
	}
}
