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
	done := make(chan int)
	go func() {
		<-ctx.Done()
		select {
		case done <- 1:
		default:
		}
	}()
	<-ctx.Done()
	time.Sleep(50 * time.Millisecond)
	<-done
}
