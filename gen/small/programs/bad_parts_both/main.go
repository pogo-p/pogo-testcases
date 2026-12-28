// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work hangs only when others filled c and drained d.
func work(ctx context.Context, c, d, never chan int) {
	d <- 1
	<-ctx.Done()
	select {
	case c <- 1:
		return
	default:
	}
	select {
	case <-d:
		return
	default:
	}
	<-never
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	c, d, never := make(chan int, 1), make(chan int, 1), make(chan int)
	wg.Go(func() { work(ctx, c, d, never) })
	c <- 1
	<-d
	<-ctx.Done()
}
