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
	i := 0
again:
	if i < 3 {
		i++
		c <- 1
		goto again
	}
	<-ctx.Done()
}
