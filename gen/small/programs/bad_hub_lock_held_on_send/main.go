// want: hangs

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
	var mu sync.Mutex
	sub := make(chan int)
	var wg sync.WaitGroup
	wg.Go(func() { <-ctx.Done(); mu.Lock(); defer mu.Unlock(); sub <- 1 })
	wg.Go(func() { <-ctx.Done(); time.Sleep(20 * time.Millisecond); mu.Lock(); defer mu.Unlock(); <-sub })
	wg.Wait()
}
