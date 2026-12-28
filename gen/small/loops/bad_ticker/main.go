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
	c := make(chan int, 8)
	t := time.NewTicker(time.Millisecond)
	defer t.Stop()
	for range 2 {
		<-t.C
		c <- 1
	}
	<-c
	<-c
	<-c
	<-ctx.Done()
}
