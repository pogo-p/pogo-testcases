// want: exits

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
	s := []int{1, 2}
	c := make(chan int)
	for range slices.Values(s) {
		go func() { c <- 1 }()
	}
	<-ctx.Done()
	for range slices.Values(s) {
		<-c
	}
}
