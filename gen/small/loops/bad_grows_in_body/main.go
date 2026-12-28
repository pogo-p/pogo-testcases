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
	xs := []int{1, 2}
	for range xs {
		xs = append(xs, 1)
		c <- 1
	}
	<-ctx.Done()
}
