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
	wg.Add(3)
	<-ctx.Done()
	func() {
		defer func() { _ = recover() }()
		for range 3 {
			defer func() { wg.Done(); panic("x") }()
		}
	}()
	wg.Wait()
}
