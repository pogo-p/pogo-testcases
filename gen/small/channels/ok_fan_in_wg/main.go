// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int)
	var wg sync.WaitGroup
	for range 2 {
		wg.Go(func() { c <- 1 })
	}
	go func() { wg.Wait(); close(c) }()
	for range c {
	}
	<-ctx.Done()
}
