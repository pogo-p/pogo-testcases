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
	var mu sync.Mutex
	f := func(bad bool) {
		mu.Lock()
		defer mu.Unlock()
		if bad {
			return
		}
	}
	<-ctx.Done()
	f(true)
	f(false)
}
