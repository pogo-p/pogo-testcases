// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work hangs when others took what it put in c.
func work(ctx context.Context, c, never chan int) {
	c <- 1
	<-ctx.Done()
	select {
	case <-c:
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
	<-c
	<-ctx.Done()
}
