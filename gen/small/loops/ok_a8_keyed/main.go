// want: exits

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
	m := &mgr{by: map[string]context.CancelFunc{}}
	m.start("a")
	m.start("b")
	<-ctx.Done()
	m.stopAll()
}

type mgr struct {
	mu sync.Mutex
	by map[string]context.CancelFunc
	wg sync.WaitGroup
}

func (m *mgr) start(k string) {
	c, cancel := context.WithCancel(context.Background())
	m.mu.Lock()
	m.by[k] = cancel
	m.mu.Unlock()
	m.wg.Go(func() { <-c.Done() })
}
func (m *mgr) stopAll() {
	m.mu.Lock()
	for k, f := range m.by {
		f()
		delete(m.by, k)
	}
	m.mu.Unlock()
	m.wg.Wait()
}
func init() {
}
