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
	c := make(chan int)
	<-ctx.Done()
	for {
		select {
		case <-c:
			return
		default:
			time.Sleep(time.Millisecond)
		}
	}
}
