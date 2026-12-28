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
	s := []int{1, 2}
	never := make(chan int)
	<-ctx.Done()
	for range slices.Backward(s) {
		<-never
	}
}
