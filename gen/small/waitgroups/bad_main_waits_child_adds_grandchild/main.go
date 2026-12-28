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
	var wg sync.WaitGroup
	b := make(chan int, 4)
	<-ctx.Done()
	wg.Add(1)
	go func() {
		wg.Done()
		time.Sleep(20 * time.Millisecond)
		wg.Add(1)
		go func() { defer wg.Done(); time.Sleep(10 * time.Millisecond); b <- 1 }()
	}()
	wg.Wait()
	close(b)
	time.Sleep(200 * time.Millisecond)
}
