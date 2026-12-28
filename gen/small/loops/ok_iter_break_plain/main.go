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
	s := []int{1, 2, 3}
	found := make(chan int, 1)
	<-ctx.Done()
	for x := range slices.Values(s) {
		if x > 1 {
			found <- x
			break
		}
	}
	<-found
}
