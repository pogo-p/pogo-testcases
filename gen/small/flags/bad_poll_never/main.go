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
	never := make(chan int)
	for {
		select {
		case <-never:
			return
		default:
		}
		time.Sleep(time.Millisecond)
	}
}
