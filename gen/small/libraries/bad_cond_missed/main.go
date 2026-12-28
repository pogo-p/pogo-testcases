// want: hangs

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
	c := sync.NewCond(&mu)
	c.Broadcast()
	<-ctx.Done()
	mu.Lock()
	c.Wait()
	mu.Unlock()
}
