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
	var wg sync.WaitGroup
	defer wg.Wait()
	for range 2 {
		c2, cancel := context.WithCancel(context.Background())
		defer cancel()
		wg.Go(func() { <-c2.Done() })
	}
	<-ctx.Done()
}
