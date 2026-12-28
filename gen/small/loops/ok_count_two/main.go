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
	c := make(chan int, 4)
	go func() {
		for range 2 {
			c <- 1
		}
	}()
	for i := 0; i < 4; i += 2 {
		<-c
	}
	<-ctx.Done()
}
