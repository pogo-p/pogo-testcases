// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sort"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	xs := []int{2, 1}
	less := func(i, j int) bool { return xs[i] < xs[j] }
	if len(os.Args) < 5 {
		less = func(i, j int) bool { select {} }
	}
	sort.Slice(xs, less)
}
