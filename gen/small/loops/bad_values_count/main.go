// want: hangs

package main

import (
	"context"
	"os/signal"
	"slices"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := []int{1, 2, 3}
	c := make(chan int, 2)
	<-ctx.Done()
	for range slices.Values(s) {
		c <- 1
	}
}
