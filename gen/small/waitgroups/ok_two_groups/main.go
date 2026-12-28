// want: exits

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
	var a, w sync.WaitGroup
	b := make(chan int, 4)
	a.Add(1)
	go func() { a.Wait(); w.Wait(); close(b) }()
	<-ctx.Done()
	w.Add(1)
	go func() { defer w.Done(); b <- 1 }()
	a.Done()
	for range b {
	}
}
