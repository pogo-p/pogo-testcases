// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var mu sync.RWMutex
	mu.RLock()
	mu.RLock()
	<-ctx.Done()
	mu.RUnlock()
	mu.RUnlock()
	mu.Lock()
	mu.Unlock()
}
