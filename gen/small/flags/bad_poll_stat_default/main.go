// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	jobs := make(chan int)
	var wg sync.WaitGroup
	wg.Go(func() {
		for {
			select {
			case <-jobs:
			default:
				time.Sleep(5 * time.Millisecond)
			}
			if _, err := os.Stat("/"); err != nil {
				return
			}
		}
	})
	<-ctx.Done()
	wg.Wait()
}
