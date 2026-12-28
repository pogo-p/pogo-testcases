// want: hangs

// One goroutine puts a value in and wants it back; another may take it.
package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	a := make(chan int, 1)
	var wg sync.WaitGroup
	wg.Add(2)
	go func() {
		defer wg.Done()
		time.Sleep(10 * time.Millisecond) // so that the other waits already
		a <- 1
		<-a
	}()
	go func() {
		defer wg.Done()
		select {
		case <-a:
		case <-ctx.Done():
		}
	}()
	wg.Wait()
}
