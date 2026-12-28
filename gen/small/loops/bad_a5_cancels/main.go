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
	var cancels []func()
	var wg sync.WaitGroup
	for range 3 {
		c, cancel := context.WithCancel(context.Background())
		cancels = append(cancels, cancel)
		wg.Go(func() { <-c.Done() })
	}
	<-ctx.Done()
	for _, f := range cancels[1:] {
		f()
	}
	wg.Wait()
}
