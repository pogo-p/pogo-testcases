// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var mu sync.Mutex
	n := 0
	go func() {
		<-ctx.Done()
		mu.Lock()
		for i := range 3000000000 {
			n += i % 7
		}
		mu.Unlock()
	}()
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
	if !mu.TryLock() {
		select {}
	}
}
