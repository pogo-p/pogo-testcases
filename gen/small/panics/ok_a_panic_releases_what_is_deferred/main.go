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
	<-ctx.Done()
	func() { defer func() { _ = recover() }(); mu.Lock(); defer mu.Unlock(); panic("x") }()
	mu.Lock()
	mu.Unlock()
}
