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
	var wg sync.WaitGroup
	wg.Add(3)
	<-ctx.Done()
	func() {
		for range 2 {
			defer wg.Done()
		}
	}()
	wg.Wait()
}
