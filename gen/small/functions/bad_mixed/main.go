// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	work, done, never := make(chan int), make(chan struct{}), make(chan struct{})
	go func() {
		defer close(done)
		for {
			select {
			case <-time.After(150 * time.Millisecond):
			case <-ctx.Done():
				return
			}
			select {
			case work <- 1:
			case <-ctx.Done():
				return
			}
		}
	}()
	a := ask(ctx, work)
	b := ask(ctx, work)
	if a && !b { // only when the second is cut short
		<-never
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
