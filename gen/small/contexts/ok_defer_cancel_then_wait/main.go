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
	var wg sync.WaitGroup
	c, cancel := context.WithCancel(context.Background())
	defer wg.Wait()
	defer cancel()
	wg.Go(func() { <-c.Done() })
	<-ctx.Done()
}
