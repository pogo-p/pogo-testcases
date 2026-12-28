// want: crashes

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	var m sync.Map
	m.Store(1, func() { time.AfterFunc(1, func() { close(c) }) })
	f, _ := m.Load(1)
	f.(func())()
	f.(func())()
	<-ctx.Done()
}
