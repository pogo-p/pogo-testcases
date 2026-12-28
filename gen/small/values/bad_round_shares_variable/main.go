// want: hangs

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
	c := make(chan int)
	var g func()
	var wg sync.WaitGroup
	for _, f := range []func(){func() { c <- 1 }, func() { <-c }} {
		g = f
		wg.Go(func() { time.Sleep(50 * time.Millisecond); g() })
	}
	<-ctx.Done()
	wg.Wait()
}
