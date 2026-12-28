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
	xs := []int{1, 2, 3}
	for _, x := range xs {
		_ = x
		c <- 1
	}
	<-ctx.Done()
}
