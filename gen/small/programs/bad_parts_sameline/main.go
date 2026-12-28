// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

// work hangs only when others filled d, which is made on the line c is.
func work(ctx context.Context, c, d, never chan int) {
	<-ctx.Done()
	select {
	case c <- 1:
	default:
	}
	select {
	case d <- 1:
	default:
		<-never
	}
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	c, d, never := make(chan int, 1), make(chan int, 1), make(chan int)
	wg.Go(func() { work(ctx, c, d, never) })
	put(c)
	put(d)
	<-ctx.Done()
}

func put(c chan int) { c <- 1 }
