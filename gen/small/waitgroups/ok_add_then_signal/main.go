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
	var wg sync.WaitGroup
	go1 := make(chan int, 1)
	b := make(chan int, 4)
	go func() { <-go1; wg.Wait(); close(b) }()
	<-ctx.Done()
	wg.Add(1)
	go1 <- 1
	go func() { defer wg.Done(); b <- 1 }()
	for range b {
	}
}
