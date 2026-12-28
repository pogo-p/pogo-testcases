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
	do := func() { mu.Lock(); defer mu.Unlock() }
	<-ctx.Done()
	for range 2 {
		do()
	}
}
