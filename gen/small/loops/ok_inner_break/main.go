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
	c := make(chan int, 3)
	for range 3 {
		for range 3 {
			c <- 1
			break
		}
	}
	<-ctx.Done()
}
