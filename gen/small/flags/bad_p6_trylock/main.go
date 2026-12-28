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
	mu.Lock()
	<-ctx.Done()
	for !mu.TryLock() {
		time.Sleep(time.Millisecond)
	}
}
