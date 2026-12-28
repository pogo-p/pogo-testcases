// want: exits

package main

import (
	"context"
	"os/signal"
	"slices"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 3)
	for range slices.Backward([]int{1, 2, 3}) {
		c <- 1
	}
	<-ctx.Done()
}
