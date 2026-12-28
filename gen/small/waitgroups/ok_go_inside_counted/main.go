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
	wg.Go(func() { <-ctx.Done(); wg.Go(func() { b <- 1 }); b <- 1 })
	go func() { wg.Wait(); close(b) }()
	for range b {
	}
}
