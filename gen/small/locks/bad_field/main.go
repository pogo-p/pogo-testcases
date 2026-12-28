// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

type guarded struct {
	mu sync.Mutex
	c  chan int
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	f := &guarded{c: make(chan int, 1)}
	go func() { f.mu.Lock(); defer f.mu.Unlock(); <-f.c }()
	time.Sleep(time.Millisecond)
	f.mu.Lock()
	f.mu.Unlock()
	<-ctx.Done()
}
