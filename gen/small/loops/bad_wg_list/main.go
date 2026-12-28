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
	for _, x := range []int{1, 2, 3} {
		wg.Add(1)
		go func() { defer wg.Done(); _ = x; c <- 1 }()
	}
	wg.Wait()
	<-c
	<-c
	<-c
	<-c
	<-ctx.Done()
}
