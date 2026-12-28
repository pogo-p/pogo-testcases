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
	var wg sync.WaitGroup
	done := func() { wg.Done() }
	wg.Add(3)
	go func() {
		for range 2 {
			done()
		}
	}()
	<-ctx.Done()
	wg.Wait()
}
