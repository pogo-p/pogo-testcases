// want: hangs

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
	ts := []func() error{func() error { <-ctx.Done(); return nil }, func() error {
		if _, err := os.Open("/nonexistent"); err != nil {
			return err
		}
		up <- 1
		return nil
	}}
	if len(os.Args) > 3 {
		ts = append(ts, func() error { return nil })
	}
	var wg sync.WaitGroup
	for _, f := range ts {
		wg.Go(func() { f() })
	}
	<-up
	wg.Wait()
}
