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
	var cs []context.CancelFunc
	var wg sync.WaitGroup
	for range 2 {
		c, x := context.WithCancel(context.Background())
		cs = append(cs, x)
		wg.Go(func() { <-c.Done() })
	}
	<-ctx.Done()
	for _, x := range cs {
		x()
	}
	wg.Wait()
}
