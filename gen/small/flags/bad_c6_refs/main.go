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
	r := &res{done: make(chan int)}
	r.get()
	r.get()
	r.get()
	go func() { <-ctx.Done(); r.put() }()
	r.put()
	<-r.done
}

type res struct {
	mu   sync.Mutex
	refs int
	done chan int
}

func (r *res) get() { r.mu.Lock(); r.refs++; r.mu.Unlock() }
func (r *res) put() {
	r.mu.Lock()
	defer r.mu.Unlock()
	r.refs--
	if r.refs == 0 {
		close(r.done)
	}
}
func init() {
}
