// want: hangs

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
	res := make(chan int, 3)
	var wg sync.WaitGroup
	for range 4 {
		wg.Go(func() { <-ctx.Done(); res <- 1 })
	}
	wg.Wait()
}
