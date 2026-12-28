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
	tok := make(chan int, 1)
	go func() {
		for ctx.Err() == nil {
			select {
			case tok <- 1:
			default:
			}
			time.Sleep(5 * time.Millisecond)
		}
	}()
	<-ctx.Done()
	time.Sleep(20 * time.Millisecond)
	<-tok
	<-tok
}
