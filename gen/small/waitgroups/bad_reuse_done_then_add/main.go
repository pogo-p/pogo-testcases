// want: crashes, rarely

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
	d := make(chan int)
	wg.Add(1)
	go func() { defer close(d); <-ctx.Done(); wg.Done(); wg.Add(1); wg.Done() }()
	wg.Wait()
	<-d
}
