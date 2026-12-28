// want: hangs

// Two goroutines meet at a channel in a package variable, which neither is given.
package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

var c, never = make(chan int), make(chan int)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	wg.Add(2)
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
