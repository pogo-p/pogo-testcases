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
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ready := make(chan int)
	var wg sync.WaitGroup
	wg.Go(func() {
		<-ctx.Done()
		if _, err := os.ReadFile("/nonexistent"); err != nil {
			return
		}
		ready <- 1
	})
	<-ctx.Done()
	<-ready
	wg.Wait()
}
