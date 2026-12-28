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
	var o sync.Once
	fs := []func(){func() { select {} }}
	<-ctx.Done()
	o.Do(fs[0])
}
