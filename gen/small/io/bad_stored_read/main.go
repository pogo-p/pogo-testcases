// want: hangs

package main

import (
	"context"
	"io"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	r, _ := io.Pipe()
	var m sync.Map
	m.Store(1, func() { _, _ = r.Read(make([]byte, 1)) })
	f, _ := m.Load(1)
	f.(func())()
	<-ctx.Done()
}
