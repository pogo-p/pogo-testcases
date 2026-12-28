// want: crashes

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
	var wg sync.WaitGroup
	b := make(chan int)
	go func() { wg.Wait(); close(b) }()
	for range 2 {
		time.Sleep(10 * time.Millisecond)
		wg.Add(1)
		go func() { defer wg.Done(); <-ctx.Done(); time.Sleep(10 * time.Millisecond); b <- 1 }()
	}
	for range b {
	}
	time.Sleep(600 * time.Millisecond)
}
