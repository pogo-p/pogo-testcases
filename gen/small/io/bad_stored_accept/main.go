// want: hangs

package main

import (
	"context"
	"net"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	l, err := net.Listen("tcp", "127.0.0.1:0")
	if err != nil {
		return
	}
	var m sync.Map
	m.Store(1, func() { _, _ = l.Accept() })
	f, _ := m.Load(1)
	f.(func())()
	<-ctx.Done()
}
