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
	res := make(chan int)
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() { <-ctx.Done(); res <- 1 })
	}
	<-res
	wg.Wait()
}
