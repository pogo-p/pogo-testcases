// want: crashes, rarely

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
	var n atomic.Int32
	n.Store(2)
	c := make(chan int)
	for range 2 {
		go func() {
			<-ctx.Done()
			n.Add(-1)
			if n.Load() == 0 {
				close(c)
			}
		}()
	}
	<-c
}
