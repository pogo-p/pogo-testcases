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
	up := make(chan int)
	ts := []func(){func() { <-ctx.Done() }}
	ts = append(ts, func() { up <- 1 })
	var wg sync.WaitGroup
	for _, f := range ts {
		wg.Go(f)
	}
	<-up
	wg.Wait()
}
