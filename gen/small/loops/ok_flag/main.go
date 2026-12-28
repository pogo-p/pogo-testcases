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
	on, i := true, 0
	for on {
		i++
		on = i < 2
		c <- 1
	}
	<-ctx.Done()
}
