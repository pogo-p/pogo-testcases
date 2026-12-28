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
	c2, cancel := context.WithCancel(ctx)
	defer cancel()
	done := make(chan int)
	go func() {
		for {
			select {
			case <-c2.Done():
				return
			case done <- 1:
				return
			}
		}
	}()
	<-ctx.Done()
	time.Sleep(20 * time.Millisecond)
	<-done
}
