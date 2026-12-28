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
	ch := make(chan int, 1)
	var wg sync.WaitGroup
	<-ctx.Done()
	go func() { wg.Add(1); defer wg.Done(); time.Sleep(10 * time.Millisecond); ch <- 1 }()
	wg.Wait()
	close(ch)
	time.Sleep(200 * time.Millisecond)
}
