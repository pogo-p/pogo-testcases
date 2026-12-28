// want: exits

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
	for range 2 {
		var wg sync.WaitGroup
		d := make(chan int)
		wg.Go(func() {})
		go func() { wg.Wait(); close(d) }()
		wg.Wait()
		<-d
	}
	<-ctx.Done()
}
