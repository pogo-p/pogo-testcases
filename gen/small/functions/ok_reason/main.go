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
	work, done, never := make(chan int), make(chan struct{}), make(chan struct{})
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
	if ask(ctx, work) {
		ask(ctx, work)
	} else if ctx.Err() == nil { // can't be: it only fails once ctx ended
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
