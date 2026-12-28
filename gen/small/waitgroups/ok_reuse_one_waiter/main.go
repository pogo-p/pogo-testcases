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
	for range 3 {
		wg.Go(func() {})
		wg.Wait()
	}
	<-ctx.Done()
	wg.Go(func() {})
	wg.Wait()
}
