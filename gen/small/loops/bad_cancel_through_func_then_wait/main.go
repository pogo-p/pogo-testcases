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
	c, x := context.WithCancel(context.Background())
	ch := make(chan int)
	f := func() { x() }
	go func() {
		for range 2 {
			select {
			case ch <- 1:
			case <-c.Done():
				return
			}
		}
	}()
	for range 1 {
		f()
	}
	time.Sleep(20 * time.Millisecond)
	<-ctx.Done()
	<-ch
}
