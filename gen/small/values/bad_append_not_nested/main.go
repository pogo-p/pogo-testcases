// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func runAll(ts ...func()) {
	var wg sync.WaitGroup
	for _, f := range ts {
		wg.Go(f)
	}
	wg.Wait()
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int)
	ts := []func(){func() { <-ctx.Done() }}
	ts = append(ts, func() { <-c })
	runAll(ts...)
}
