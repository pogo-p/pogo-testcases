// want: exits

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
	in := make(chan int)
	done := make(chan int)
	go func() {
		defer close(done)
		var buf []int
		t := time.NewTicker(20 * time.Millisecond)
		defer t.Stop()
		for {
			select {
			case v, ok := <-in:
				if !ok {
					return
				}
				buf = append(buf, v)
			case <-t.C:
				buf = nil
			}
		}
	}()
	for ctx.Err() == nil {
		select {
		case in <- 1:
		case <-ctx.Done():
		}
	}
	close(in)
	<-done
}
