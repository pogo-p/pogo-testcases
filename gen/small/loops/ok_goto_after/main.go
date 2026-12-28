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
	c <- 1
	i++
	if i < 3 {
		goto again
	}
	<-ctx.Done()
}
