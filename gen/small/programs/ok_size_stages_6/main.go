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
	in := make(chan int)
	wg.Go(func() {
		defer close(in)
		for {
			select {
			case in <- 1:
			case <-ctx.Done():
				return
			}
		}
	})
	o0 := make(chan int)
	wg.Go(func() {
		defer close(o0)
		for v := range in {
			o0 <- v
		}
	})
	o1 := make(chan int)
	wg.Go(func() {
		defer close(o1)
		for v := range o0 {
			o1 <- v
		}
	})
	o2 := make(chan int)
	wg.Go(func() {
		defer close(o2)
		for v := range o1 {
			o2 <- v
		}
	})
	o3 := make(chan int)
	wg.Go(func() {
		defer close(o3)
		for v := range o2 {
			o3 <- v
		}
	})
	o4 := make(chan int)
	wg.Go(func() {
		defer close(o4)
		for v := range o3 {
			o4 <- v
		}
	})
	o5 := make(chan int)
	wg.Go(func() {
		defer close(o5)
		for v := range o4 {
			o5 <- v
		}
	})
	for range o5 {
	}
	wg.Wait()
}
