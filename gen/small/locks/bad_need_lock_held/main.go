// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var mu sync.Mutex
	c := make(chan int)
	go func() { mu.Lock(); defer mu.Unlock(); <-c }()
	<-ctx.Done()
	mu.Lock()
	mu.Unlock()
}
