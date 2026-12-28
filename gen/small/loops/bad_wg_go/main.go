// want: hangs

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
	c := make(chan int, 8)
	var wg sync.WaitGroup
	for range 3 {
		wg.Go(func() { c <- 1 })
	}
	wg.Wait()
	<-c
	<-c
	<-c
	<-c
	<-ctx.Done()
}
