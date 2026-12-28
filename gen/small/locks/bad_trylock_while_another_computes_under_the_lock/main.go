// want: hangs, rarely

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
	var mu sync.Mutex
	go func() { <-ctx.Done(); mu.Lock(); println(); mu.Unlock() }()
	<-ctx.Done()
	if !mu.TryLock() {
		select {}
	}
}
