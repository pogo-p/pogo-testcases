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
	type cache struct {
		sync.Mutex
		n int
	}
	c := &cache{}
	inc := func() { c.Lock(); defer c.Unlock(); c.n++ }
	<-ctx.Done()
	c.Lock()
	inc()
	c.Unlock()
}
