// want: hangs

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
	hd := make(chan int)
	go func() {
		defer close(hd)
		for {
			select {
			case <-reg:
			case c := <-unreg:
				close(c)
			case <-ctx.Done():
				return
			}
		}
	}()
	for range 2 {
		wg.Go(func() {
			c := make(chan int, 1)
			reg <- c
			<-ctx.Done()
			<-hd
			unreg <- c
			<-c
		})
	}
	wg.Wait()
}
