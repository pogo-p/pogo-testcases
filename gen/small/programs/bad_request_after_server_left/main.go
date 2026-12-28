// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	reqs := make(chan int)
	go func() {
		for {
			select {
			case <-reqs:
			case <-ctx.Done():
				return
			}
		}
	}()
	<-ctx.Done()
	time.Sleep(20 * time.Millisecond)
	reqs <- 1
}
