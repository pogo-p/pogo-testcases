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
	var wg sync.WaitGroup
	wg.Add(1)
	go func() {
		if _, err := os.ReadFile("/nonexistent"); err != nil {
			return
		}
		wg.Done()
	}()
	<-ctx.Done()
	wg.Wait()
}
