// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	up := make(chan int)
	ts := []func(){func() { up <- 1 }, func() { <-ctx.Done() }}
	if len(os.Args) > 3 {
		ts = append(ts, func() {})
	}
	var wg sync.WaitGroup
	for _, f := range ts {
		wg.Go(f)
	}
	<-up
	wg.Wait()
}
