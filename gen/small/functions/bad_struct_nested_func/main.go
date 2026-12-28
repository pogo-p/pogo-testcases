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
	type in struct{ f func() }
	type out struct{ i in }
	xs := []out{{in{func() {}}}, {in{func() { select {} }}}}
	<-ctx.Done()
	for _, x := range xs {
		x.i.f()
	}
}
