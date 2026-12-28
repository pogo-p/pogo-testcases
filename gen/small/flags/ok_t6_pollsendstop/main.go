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
	n := make(chan int)
	go func() {
		for range n {
		}
	}()
	for {
		select {
		case <-ctx.Done():
			return
		default:
		}
		select {
		case n <- 1:
		default:
		}
		time.Sleep(time.Millisecond)
	}
}
