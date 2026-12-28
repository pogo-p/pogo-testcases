// want: crashes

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
	go func() { close(ch) }()
	go func() { ch <- 1 }()
	<-ctx.Done()
	mu.Lock()
	n++
	mu.Unlock()
}
