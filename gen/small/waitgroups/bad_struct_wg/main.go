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
	type s struct {
		wg sync.WaitGroup
		b  chan int
	}
	x := &s{b: make(chan int, 4)}
	go func() { x.wg.Wait(); close(x.b) }()
	<-ctx.Done()
	time.Sleep(10 * time.Millisecond)
	x.wg.Add(1)
	go func() { defer x.wg.Done(); x.b <- 1 }()
	time.Sleep(200 * time.Millisecond)
}
