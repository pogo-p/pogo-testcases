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
	b := make(chan int, 2)
	wg.Add(1)
	go func() { wg.Wait(); close(b) }()
	go func() { defer wg.Done(); <-ctx.Done(); wg.Add(1); go func() { defer wg.Done(); b <- 1 }(); b <- 1 }()
	for range b {
	}
}
