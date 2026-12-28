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
	var mu sync.Mutex
	f := func(bad bool) {
		mu.Lock()
		if bad {
			return
		}
		mu.Unlock()
	}
	<-ctx.Done()
	f(true)
	f(false)
}
