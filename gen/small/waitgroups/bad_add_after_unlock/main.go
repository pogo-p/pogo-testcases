// want: crashes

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
	var wg sync.WaitGroup
	b := make(chan int, 4)
	mu.Lock()
	go func() { mu.Lock(); mu.Unlock(); wg.Wait(); close(b) }()
	<-ctx.Done()
	mu.Unlock()
	time.Sleep(20 * time.Millisecond)
	wg.Add(1)
	go func() { defer wg.Done(); time.Sleep(10 * time.Millisecond); b <- 1 }()
	time.Sleep(200 * time.Millisecond)
}
