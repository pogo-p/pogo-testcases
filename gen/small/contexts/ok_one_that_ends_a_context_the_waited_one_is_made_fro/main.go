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
	up, end := context.WithCancel(context.Background())
	down, off := context.WithCancel(up)
	defer off()
	go func() { <-ctx.Done(); end() }()
	<-down.Done()
	<-ctx.Done()
	mu.Lock()
	n++
	mu.Unlock()
}
