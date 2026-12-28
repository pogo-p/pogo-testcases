// want: exits

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var left atomic.Int64
	left.Store(2)
	done := make(chan int)
	for range 2 {
		go func() {
			<-ctx.Done()
			if left.Add(-1) == 0 {
				close(done)
			}
		}()
	}
	<-done
}
