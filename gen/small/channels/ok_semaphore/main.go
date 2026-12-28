// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	sem := make(chan int, 2)
	var wg sync.WaitGroup
	for range 3 {
		wg.Go(func() { sem <- 1; defer func() { <-sem }() })
	}
	wg.Wait()
	<-ctx.Done()
}
