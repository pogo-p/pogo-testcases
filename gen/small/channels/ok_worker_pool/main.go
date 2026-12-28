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
	jobs := make(chan int, 3)
	var wg sync.WaitGroup
	for range 2 {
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
		time.Sleep(5 * time.Millisecond)
	}
	close(jobs)
	wg.Wait()
}
