// want: hangs, rarely

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work hangs only when put holds mu as it looks.
func work(ctx context.Context, mu *sync.Mutex, never chan int) {
	<-ctx.Done()
	if mu.TryLock() {
		mu.Unlock()
		return
	}
	<-never
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	var mu sync.Mutex
	never := make(chan int)
	wg.Go(func() { work(ctx, &mu, never) })
	put(ctx, &mu)
}

func put(ctx context.Context, mu *sync.Mutex) {
	for range 2 {
		mu.Lock()
		mu.Unlock()
	}
	<-ctx.Done()
	mu.Lock()
	mu.Unlock()
}
