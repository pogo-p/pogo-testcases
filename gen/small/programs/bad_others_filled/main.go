// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work hangs when others filled c.
func work(ctx context.Context, c, never chan int) {
	<-ctx.Done()
	select {
	case c <- 1:
	default:
		<-never
	}
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	c, never := make(chan int, 1), make(chan int)
	wg.Go(func() { work(ctx, c, never) })
	c <- 1
	<-ctx.Done()
}
