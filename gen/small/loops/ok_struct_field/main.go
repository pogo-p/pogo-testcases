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
	var s struct{ i int }
	for s.i = 0; s.i < 3; s.i++ {
		c <- 1
	}
	<-ctx.Done()
}
