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
	c := make(chan int, 3)
	c <- 1
	c <- 1
	c <- 1
	n := make(chan int)
	i := 0
	for {
		if i < 3 {
			i++
			<-c
			continue
		}
		i++
		select {
		case <-n:
			return
		case <-time.After(time.Millisecond):
		}
	}
}
