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
	fs := map[string]func(int, int) int{"a": func(int, int) int { select {} }}
	<-ctx.Done()
	slices.SortFunc([]int{1, 2}, fs["a"])
}
