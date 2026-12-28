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
	c := make(chan int, 20)
	for range 4 {
		wg.Go(func() { c <- 1 })
	}
	<-ctx.Done()
	wg.Wait()
}
