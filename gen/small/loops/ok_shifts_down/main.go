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
	for i := 4; i > 0; i >>= 1 {
		c <- 1
	}
	<-ctx.Done()
}
