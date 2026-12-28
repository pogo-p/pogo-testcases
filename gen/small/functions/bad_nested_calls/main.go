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
			case <-time.After(70 * time.Millisecond):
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
	pair := func() bool { return ask(ctx, work) && ask(ctx, work) }
	if pair() && !pair() { // only when the second pair is cut short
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
