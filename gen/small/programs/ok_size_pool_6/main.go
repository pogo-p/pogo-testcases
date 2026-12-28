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
	jobs := make(chan int, 2)
	for range 6 {
		wg.Go(func() {
			for range jobs {
			}
		})
	}
	for ctx.Err() == nil {
		select {
		case jobs <- 1:
		case <-ctx.Done():
		}
	}
	close(jobs)
	wg.Wait()
}
