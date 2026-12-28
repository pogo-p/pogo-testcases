// want: exits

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
	quit := make(chan int)
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() { <-quit })
	}
	<-ctx.Done()
	close(quit)
	wg.Wait()
}
