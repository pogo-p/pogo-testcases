// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func work(ctx context.Context, to, from chan int) {
	<-ctx.Done()
	<-from
	to <- 1
}

// other sends before it waits.
func other(to, from chan int) {
	to <- 1
	<-from
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	a, b := make(chan int, 1), make(chan int, 1)
	wg.Go(func() { work(ctx, a, b) })
	wg.Go(func() { other(b, a) })
}
