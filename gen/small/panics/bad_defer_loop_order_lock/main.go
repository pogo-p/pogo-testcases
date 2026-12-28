// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 1)
	var mu sync.Mutex
	<-ctx.Done()
	mu.Lock()
	func() {
		for range 2 {
			defer func() { mu.Lock(); c <- 1 }()
			defer func() { mu.Unlock() }()
		}
	}()
}
