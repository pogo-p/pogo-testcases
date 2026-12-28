// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"sync/atomic"
	"syscall"
)

type refs struct {
	mu   sync.Mutex
	n    int
	done chan int
}

func (r *refs) get() { r.mu.Lock(); r.n++; r.mu.Unlock() }

func (r *refs) put() {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.n--
	if r.n == 0 {
		close(r.done)
	}
}

type group struct {
	n    atomic.Int32
	done chan int
}

func (g *group) add(k int) { g.n.Add(int32(k)) }

func (g *group) end() {
	if g.n.Add(-1) == 0 {
		close(g.done)
	}
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var n atomic.Int64
	c := make(chan int)
	_, _ = &n, c
	n.Store(5)
	n.Add(-2)
	if n.Load() >= 4 {
		<-c
	}
	if n.Load() <= 2 {
		<-c
	}
	if n.Load() != 3 {
		<-c
	}
	if n.Load() > 3 {
		<-c
	}
	if n.Load() < 3 {
		<-c
	}
	<-ctx.Done()
}
