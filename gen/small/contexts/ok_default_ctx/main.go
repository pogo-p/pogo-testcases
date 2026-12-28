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
	jobs := make(chan int)
	for {
		select {
		case <-ctx.Done():
			return
		case <-jobs:
		default:
			time.Sleep(time.Millisecond)
		}
	}
}
