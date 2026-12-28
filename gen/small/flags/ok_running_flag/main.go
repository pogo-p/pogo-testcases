// want: exits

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
	running := true
	var mu sync.Mutex
	c := make(chan int)
	go func() {
		for {
			mu.Lock()
			r := running
			mu.Unlock()
			if !r {
				break
			}
			time.Sleep(time.Millisecond)
		}
		close(c)
	}()
	<-ctx.Done()
	mu.Lock()
	running = false
	mu.Unlock()
	<-c
}
