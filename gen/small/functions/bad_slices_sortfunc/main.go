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
	s := []int{2, 1}
	<-ctx.Done()
	slices.SortFunc(s, func(a, b int) int { select {} })
}
