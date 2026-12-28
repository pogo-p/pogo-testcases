// want: crashes, rarely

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
	closed := false
	c := make(chan int)
	end := func() {
		mu.Lock()
		was := closed
		mu.Unlock()
		if !was {
			close(c)
			mu.Lock()
			closed = true
			mu.Unlock()
		}
	}
	go func() { <-ctx.Done(); end() }()
	<-ctx.Done()
	end()
	time.Sleep(10 * time.Millisecond)
}
