// want: hangs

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
	wg.Go(func() {
		for ctx.Err() == nil {
			c <- 1
		}
	})
	<-ctx.Done()
	wg.Wait()
}
