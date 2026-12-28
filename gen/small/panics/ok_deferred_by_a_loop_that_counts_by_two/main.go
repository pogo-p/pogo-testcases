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
	wg.Add(2)
	<-ctx.Done()
	func() {
		for i := 0; i < 4; i += 2 {
			defer wg.Done()
		}
	}()
	wg.Wait()
}
