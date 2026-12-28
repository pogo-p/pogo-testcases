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
	var wg sync.WaitGroup
	never := make(chan int)
	for i := range 4 {
		wg.Go(func() {
			<-ctx.Done()
			if i == 3 {
				<-never
			}
		})
	}
	wg.Wait()
}
