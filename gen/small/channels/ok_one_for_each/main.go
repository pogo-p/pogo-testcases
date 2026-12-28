// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var wg sync.WaitGroup
	_ = &wg
	in := os.Args
	c := make(chan int, len(in))
	for range in {
		wg.Go(func() { c <- 1 })
	}
	<-ctx.Done()
	wg.Wait()
}
