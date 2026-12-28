// want: hangs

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
	defer cancel()
	defer wg.Wait()
	wg.Go(func() { <-c.Done() })
	<-ctx.Done()
}
