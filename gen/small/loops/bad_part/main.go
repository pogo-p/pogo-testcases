// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 1)
	xs := []int{1, 2, 3}
	for range xs[1:] {
		c <- 1
	}
	<-ctx.Done()
}
