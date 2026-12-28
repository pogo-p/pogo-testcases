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
	_ = ctx
	c := make(chan int)
	close(c)
	n := 0
	for {
		select {
		case <-c:
			n++
		case <-time.After(time.Hour):
			return
		}
	}
}
