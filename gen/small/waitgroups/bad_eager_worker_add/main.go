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
	jobs := make(chan int)
	res := make(chan int, 1)
	var wg sync.WaitGroup
	go func() {
		for range jobs {
			go func() { wg.Add(1); defer wg.Done(); time.Sleep(5 * time.Millisecond); res <- 1 }()
		}
	}()
	<-ctx.Done()
	jobs <- 1
	close(jobs)
	wg.Wait()
	close(res)
	time.Sleep(100 * time.Millisecond)
}
