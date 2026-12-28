// want: exits

// As in bad_take_back, but it waits for the signal too.
package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	a := make(chan int, 1)
	var wg sync.WaitGroup
	wg.Go(func() {
		select {
		case <-a:
		case <-ctx.Done():
		}
	})
	wg.Go(func() {
		a <- 1
		select {
		case <-a:
		case <-ctx.Done():
		}
	})
	wg.Wait()
}
