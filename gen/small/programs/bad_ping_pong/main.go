// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func ping(ctx context.Context, to, from chan int) {
	<-ctx.Done()
	<-from
	to <- 1
}

func pong(ctx context.Context, to, from chan int) {
	<-ctx.Done()
	<-from
	to <- 1
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	a, b := make(chan int, 1), make(chan int, 1)
	var wg sync.WaitGroup
	wg.Go(func() { ping(ctx, a, b) })
	wg.Go(func() { pong(ctx, b, a) })
	wg.Wait()
}
