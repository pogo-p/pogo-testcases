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
	go1 := make(chan int, 1)
	b := make(chan int, 4)
	go func() { <-go1; wg.Wait(); close(b) }()
	<-ctx.Done()
	go1 <- 1
	time.Sleep(20 * time.Millisecond)
	wg.Add(1)
	go func() { defer wg.Done(); time.Sleep(10 * time.Millisecond); b <- 1 }()
	time.Sleep(200 * time.Millisecond)
}
