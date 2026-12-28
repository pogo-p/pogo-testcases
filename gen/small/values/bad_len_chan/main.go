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
	c := make(chan int, 1)
	c <- 1
	<-ctx.Done()
	for len(c) > 0 {
		time.Sleep(time.Millisecond)
	}
}
