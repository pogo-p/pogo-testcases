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
	var mu sync.RWMutex
	<-ctx.Done()
	mu.RLock()
	mu.RUnlock()
	mu.Lock()
	mu.Unlock()
}
