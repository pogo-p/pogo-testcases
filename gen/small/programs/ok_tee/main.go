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
	in, a, b := make(chan int), make(chan int), make(chan int)
	var wg sync.WaitGroup
	go func() {
		defer close(in)
		for ctx.Err() == nil {
			in <- 1
		}
	}()
	go func() {
		defer close(a)
		defer close(b)
		for v := range in {
			a <- v
			b <- v
		}
	}()
	wg.Go(func() {
		for range a {
		}
	})
	wg.Go(func() {
		for range b {
		}
	})
	wg.Wait()
}
