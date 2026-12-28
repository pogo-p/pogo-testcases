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
	type shard struct {
		mu sync.Mutex
		m  map[int]int
	}
	ss := make([]shard, 2)
	<-ctx.Done()
	for i := range ss {
		ss[i].mu.Lock()
	}
	for i := range ss {
		ss[i].mu.Unlock()
	}
}
