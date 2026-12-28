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
	d := make(chan int)
	wg.Go(func() { <-ctx.Done() })
	go func() { wg.Wait(); close(d) }()
	wg.Wait()
	<-d
	wg.Go(func() {})
	wg.Wait()
}
