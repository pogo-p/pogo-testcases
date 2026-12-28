// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	work, done := make(chan int), make(chan struct{})
	go func() {
		defer close(done)
		for {
			select {
			case work <- 1:
			case <-ctx.Done():
				return
			}
		}
	}()
	for ask(ctx, work) {
		if !ask(ctx, work) {
			break
		}
	}
	<-done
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
