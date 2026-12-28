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
	var mu sync.Mutex
	f := func() error {
		mu.Lock()
		if _, err := os.ReadFile("/nonexistent"); err != nil {
			return err
		}
		mu.Unlock()
		return nil
	}
	<-ctx.Done()
	_ = f()
	_ = f()
}
