// want: exits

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
	a := make(chan int)
	var wg sync.WaitGroup
	wg.Go(func() {
		for {
			select {
			case a <- 1:
			case <-ctx.Done():
				return
			}
		}
	})
	wg.Go(func() {
		for {
			select {
			case <-a:
				time.Sleep(5 * time.Millisecond)
			case <-ctx.Done():
				return
			}
		}
	})
	wg.Wait()
}
