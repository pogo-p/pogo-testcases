// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"slices"
	"sync"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	for range slices.Values([]int{1, 2}) {
		wg.Go(func() { <-ctx.Done() })
	}
	wg.Wait()
}
