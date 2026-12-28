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
	<-ctx.Done()
	for i := range 3 {
		if i > 5 {
			time.Sleep(1)
			continue
		}
		<-c
	}
}
