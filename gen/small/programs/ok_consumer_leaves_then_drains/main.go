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
	out := make(chan int)
	var wg sync.WaitGroup
	wg.Go(func() {
		defer close(out)
		for ctx.Err() == nil {
			out <- 1
		}
	})
	func() {
		for {
			select {
			case <-ctx.Done():
				return
			case <-out:
			}
		}
	}()
	for range out {
	}
	wg.Wait()
}
