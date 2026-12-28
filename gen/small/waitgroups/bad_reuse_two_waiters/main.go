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
	b := make(chan int)
	wg.Add(1)
	go func() { <-ctx.Done(); wg.Done() }()
	go func() { wg.Wait(); wg.Go(func() { <-b }); close(b) }()
	wg.Wait()
	wg.Wait()
}
