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
	ls := []func(){func() { <-ctx.Done() }, func() { <-ctx.Done() }}
	var wg sync.WaitGroup
	for i, f := range ls {
		if i < 1 {
			wg.Add(1)
		}
		go f()
	}
	<-ctx.Done()
	wg.Wait()
}
