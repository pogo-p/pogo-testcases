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
	type s struct {
		mu sync.Mutex
		n  int
	}
	x := &s{}
	var visit func(d int)
	visit = func(d int) {
		x.mu.Lock()
		defer x.mu.Unlock()
		if d > 0 {
			visit(d - 1)
		}
	}
	<-ctx.Done()
	visit(1)
}
