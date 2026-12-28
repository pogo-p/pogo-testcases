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
	in := make(chan int, 10)
	done := make(chan struct{})
	go func() {
		defer close(done)
		t := time.NewTicker(time.Millisecond)
		defer t.Stop()
		var buf []int
		for {
			select {
			case v, ok := <-in:
				if !ok {
					return
				}
				buf = append(buf, v)
				if len(buf) > 100 {
					buf = buf[:0]
				}
			case <-t.C:
				buf = buf[:0]
			}
		}
	}()
	for i := 0; ctx.Err() == nil; i++ {
		select {
		case in <- i:
		case <-ctx.Done():
		}
	}
	close(in)
	<-done
}
