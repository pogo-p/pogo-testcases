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
	ch := make(chan int)
	<-ctx.Done()
	xs := []int{2, 1}
	slices.SortFunc(xs, func(a, b int) int { <-ch; return a - b })
}
