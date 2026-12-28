// want: hangs, rarely

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	var mu sync.Mutex
	go func() { <-ctx.Done(); mu.Lock(); time.Sleep(1); mu.Unlock() }()
	<-ctx.Done()
	if !mu.TryLock() {
		select {}
	}
}
