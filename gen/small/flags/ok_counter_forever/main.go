// want: exits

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
	c := make(chan int, 3)
	c <- 1
	c <- 1
	c <- 1
	i := 0
	for {
		if i < 3 {
			i++
			<-c
			continue
		}
		i++
		select {
		case <-ctx.Done():
			return
		case <-time.After(time.Millisecond):
		}
	}
}
