// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

var _, _ = os.Stat, time.Sleep

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	run, cancel := context.WithCancel(ctx)
	defer cancel()
	for range 2 {
		wg.Go(func() {
			if _, err := os.Stat("x"); err != nil {
				cancel()
			}
		})
	}
	wg.Go(func() {
		if _, err := os.Stat("x"); err != nil {
			cancel()
		}
	})
	wg.Go(func() { <-run.Done() })
	wg.Wait()
	<-ctx.Done()
}
