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
	var sm sync.Map
	sm.Store(1, 2)
	<-ctx.Done()
	sm.Range(func(k, v any) bool { select {} })
}
