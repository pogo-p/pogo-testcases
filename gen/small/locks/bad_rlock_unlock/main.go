// want: crashes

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
	var mu sync.RWMutex
	n := 0
	<-ctx.Done()
	mu.RLock()
	n++
	mu.Unlock()
}
