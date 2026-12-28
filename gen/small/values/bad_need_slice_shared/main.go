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
	var subs []chan int
	go func() { mu.Lock(); subs = append(subs, make(chan int)); mu.Unlock() }()
	<-ctx.Done()
	mu.Lock()
	defer mu.Unlock()
	for _, s := range subs {
		s <- 1
	}
}
