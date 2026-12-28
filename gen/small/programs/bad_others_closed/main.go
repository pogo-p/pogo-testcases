// want: crashes

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
	"time"
)

// work closes c, which others may still send on.
func work(ctx context.Context, c chan int) {
	<-ctx.Done()
	close(c)
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	defer wg.Wait()
	c := make(chan int, 1)
	wg.Go(func() { work(ctx, c) })
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
	c <- 1
}
