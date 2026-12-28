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
	ready := make(chan int)
	load := sync.OnceValue(func() int { <-ready; return 1 })
	<-ctx.Done()
	close(ready)
	_ = load()
}
