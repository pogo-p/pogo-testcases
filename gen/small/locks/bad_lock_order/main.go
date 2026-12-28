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
	var a, b sync.Mutex
	var wg sync.WaitGroup
	wg.Go(func() {
		<-ctx.Done()
		a.Lock()
		time.Sleep(50 * time.Millisecond)
		b.Lock()
		b.Unlock()
		a.Unlock()
	})
	wg.Go(func() {
		<-ctx.Done()
		b.Lock()
		time.Sleep(50 * time.Millisecond)
		a.Lock()
		a.Unlock()
		b.Unlock()
	})
	wg.Wait()
}
