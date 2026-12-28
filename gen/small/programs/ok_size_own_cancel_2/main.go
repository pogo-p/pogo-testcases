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
	var wg sync.WaitGroup
	c0, cancel0 := context.WithCancel(context.Background())
	wg.Go(func() { <-c0.Done() })
	c1, cancel1 := context.WithCancel(context.Background())
	wg.Go(func() { <-c1.Done() })
	<-ctx.Done()
	cancel0()
	cancel1()
	wg.Wait()
}
