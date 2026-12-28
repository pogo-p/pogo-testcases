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
	res := make(chan int, 3)
	var wg sync.WaitGroup
	<-ctx.Done()
	for range 3 {
		go func() { wg.Add(1); defer wg.Done(); time.Sleep(5 * time.Millisecond); res <- 1 }()
	}
	wg.Wait()
	close(res)
	time.Sleep(100 * time.Millisecond)
}
