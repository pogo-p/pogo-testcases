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
	for i := 0; i < limit; i++ {
		c <- 1
	}
	<-ctx.Done()
}

var limit = 3
