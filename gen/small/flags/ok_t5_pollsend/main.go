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
	for {
		select {
		case n <- 1:
		default:
		}
		if ctx.Err() != nil {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
