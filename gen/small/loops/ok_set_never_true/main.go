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
	type q struct {
		mu   sync.Mutex
		done bool
	}
	k := &q{done: false}
	c := make(chan int)
	go func() {
		k.mu.Lock()
		if !k.done {
			close(c)
		}
		k.done = false
		k.mu.Unlock()
	}()
	<-ctx.Done()
	<-c
}
