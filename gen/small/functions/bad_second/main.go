// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	work, never := make(chan int), make(chan struct{})
	go func() {
		for {
			select {
			case work <- 1:
			case <-ctx.Done():
				return
			}
		}
	}()
	ask(ctx, work)
	ask(ctx, work)
	<-never // only after the second
}

// ask waits twice, and says whether it got both values.
func ask(ctx context.Context, work chan int) bool {
	select {
	case <-work:
	case <-ctx.Done():
		return false
	}
	select {
	case <-work:
		return true
	case <-ctx.Done():
		return false
	}
}
