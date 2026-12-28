// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work drops what does not fit: it never hangs.
func work(ctx context.Context, c chan int) {
	for {
		select {
		case c <- 1:
		default:
		}
		select {
		case <-ctx.Done():
			return
		case <-c:
		}
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	c := make(chan int, 1)
	wg.Go(func() { work(ctx, c) })
	select {
	case c <- 1:
	default:
	}
	select {
	case <-c:
	case <-ctx.Done():
	}
}
