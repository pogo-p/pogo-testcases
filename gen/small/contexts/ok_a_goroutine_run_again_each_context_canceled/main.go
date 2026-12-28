// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	d := make(chan int)
	for range 2 {
		go func() {
			c, cancel := context.WithCancel(context.Background())
			wg.Go(func() { <-c.Done() })
			cancel()
			d <- 1
		}()
		<-d
	}
	<-ctx.Done()
	wg.Wait()
}
