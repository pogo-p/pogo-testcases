// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var mu sync.Mutex
	go func() { mu.Lock(); defer mu.Unlock() }()
	<-ctx.Done()
	mu.Lock()
	mu.Unlock()
}
