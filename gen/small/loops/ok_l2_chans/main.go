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
	var qs []chan int
	var wg sync.WaitGroup
	for range 3 {
		q := make(chan int)
		qs = append(qs, q)
		wg.Go(func() { <-q })
	}
	<-ctx.Done()
	for _, q := range qs {
		close(q)
	}
	wg.Wait()
}
