// want: hangs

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
	c := sync.NewCond(&mu)
	<-ctx.Done()
	mu.Lock()
	c.Wait()
	mu.Unlock()
}
