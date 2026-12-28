// want: crashes, rarely

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	d := make(chan int)
	wg.Go(func() { <-ctx.Done() })
	go func() { defer close(d); <-ctx.Done(); wg.Go(func() {}) }()
	wg.Wait()
	<-d
	wg.Wait()
}
