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
	t := time.NewTimer(time.Hour)
	ev := make(chan int)
	go func() {
		for {
			select {
			case ev <- 1:
			case <-ctx.Done():
				return
			}
		}
	}()
	for {
		select {
		case <-ev:
			if !t.Stop() {
				select {
				case <-t.C:
				default:
				}
			}
			t.Reset(time.Millisecond)
		case <-t.C:
		case <-ctx.Done():
			return
		}
	}
}
