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
	c := make(chan int, 2)
	for i := range 5 {
		if i == 2 {
			break
		}
		c <- 1
	}
	<-ctx.Done()
}
