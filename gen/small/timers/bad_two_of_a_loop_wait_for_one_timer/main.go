// want: hangs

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
	t := time.NewTimer(1)
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() { <-t.C })
	}
	<-ctx.Done()
	wg.Wait()
}
