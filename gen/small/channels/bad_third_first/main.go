// want: hangs

// The first goroutine has the channel too, though it is at neither end of it: the others still meet there.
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
	c, never := make(chan int), make(chan int)
	var wg sync.WaitGroup
	wg.Add(3)
	go func() {
		defer wg.Done()
		r := c
		if ctx.Err() != nil {
			r = nil
		}
		if r != nil {
			<-ctx.Done()
		}
	}()
	go func() {
		defer wg.Done()
		select {
		case c <- 1:
		case <-ctx.Done():
		}
	}()
	go func() {
		defer wg.Done()
		select {
		case <-c:
			<-never
		case <-ctx.Done():
		}
	}()
	wg.Wait()
}
