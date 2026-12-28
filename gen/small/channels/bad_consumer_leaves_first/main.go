// want: hangs, rarely

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c, done := make(chan int), make(chan int)
	go func() {
		defer close(done)
		for {
			select {
			case c <- 1:
			}
			if ctx.Err() != nil {
				c <- 2
				return
			}
		}
	}()
	for {
		select {
		case <-c:
			continue
		case <-ctx.Done():
		}
		break
	}
	<-done
}
