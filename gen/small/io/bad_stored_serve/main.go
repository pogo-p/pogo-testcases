// want: hangs

package main

import (
	"context"
	"net/http"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var m sync.Map
	m.Store(1, func() { _ = http.ListenAndServe("127.0.0.1:0", nil) })
	f, _ := m.Load(1)
	f.(func())()
	<-ctx.Done()
}
