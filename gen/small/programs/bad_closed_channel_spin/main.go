// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	ch := make(chan int)
	var wg sync.WaitGroup
	wg.Go(func() {
		for {
			if _, ok := <-ch; !ok {
				continue
			}
			return
		}
	})
	<-ctx.Done()
	close(ch)
	wg.Wait()
}
