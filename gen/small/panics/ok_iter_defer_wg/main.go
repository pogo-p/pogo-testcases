// want: exits

package main

import (
	"context"
	"os/signal"
	"slices"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := []int{1}
	var wg sync.WaitGroup
	<-ctx.Done()
	func() {
		for range slices.Values(s) {
			wg.Add(1)
			defer wg.Done()
		}
	}()
	wg.Wait()
}
