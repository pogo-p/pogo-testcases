// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	f := func() {}
	if len(os.Args) == 1 {
		f = func() { select {} }
	}
	<-ctx.Done()
	f()
}
