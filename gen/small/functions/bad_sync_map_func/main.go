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
	m.Store(1, func() { select {} })
	<-ctx.Done()
	f, _ := m.Load(1)
	f.(func())()
}
