// want: exits

package main

import (
	"context"
	"os/signal"
	"slices"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := []int{1, 2}
	var wg sync.WaitGroup
	wg.Add(len(s))
	for range slices.Values(s) {
		go func() { <-ctx.Done(); wg.Done() }()
	}
	wg.Wait()
}
