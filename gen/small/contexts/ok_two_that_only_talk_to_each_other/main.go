// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

var mu sync.Mutex
var n int

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	ch, more := make(chan int), make(chan int)
	_, _ = ch, more
	go func() {
		for {
			ch <- 1
		}
	}()
	go func() {
		for {
			<-ch
		}
	}()
	<-ctx.Done()
	mu.Lock()
	n++
	mu.Unlock()
}
