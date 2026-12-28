// want: hangs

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
	_ = ctx
	var mu sync.Mutex
	go func() {
		mu.Lock()
		defer mu.Unlock()
		for {
			time.Sleep(10 * time.Millisecond)
		}
	}()
	<-ctx.Done()
	mu.Lock()
	mu.Unlock()
}
