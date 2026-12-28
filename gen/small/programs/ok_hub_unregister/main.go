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
	reg, unreg := make(chan chan int), make(chan chan int)
	var wg sync.WaitGroup
	hctx, hstop := context.WithCancel(context.Background())
	hd := make(chan int)
	go func() {
		defer close(hd)
		subs := map[chan int]bool{}
		for {
			select {
			case c := <-reg:
				subs[c] = true
			case c := <-unreg:
				delete(subs, c)
				close(c)
			case <-hctx.Done():
				return
			}
		}
	}()
	for range 2 {
		wg.Go(func() { c := make(chan int, 1); reg <- c; <-ctx.Done(); unreg <- c; <-c })
	}
	wg.Wait()
	hstop()
	<-hd
}
