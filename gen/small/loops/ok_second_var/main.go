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
	for i, j := 0, 0; j < 3; i, j = i+2, j+1 {
		_ = i
		c <- 1
	}
	<-ctx.Done()
}
