// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	f := func() {}
	if len(os.Args) < 5 {
		f = func() { select {} }
	}
	<-ctx.Done()
	sync.OnceFunc(f)()
}
