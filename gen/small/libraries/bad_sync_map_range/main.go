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
	var m sync.Map
	m.Store(1, 1)
	<-ctx.Done()
	m.Range(func(k, v any) bool { select {} })
}
