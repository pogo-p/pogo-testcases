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
	var wg sync.WaitGroup
	var start func()
	start = func() {
		wg.Go(func() {
			select {
			case <-ctx.Done():
			case <-time.After(30 * time.Millisecond):
			}
			start()
		})
	}
	start()
	<-ctx.Done()
	wg.Wait()
}
