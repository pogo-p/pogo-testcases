// want: crashes

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var m map[int]int
	var wg sync.WaitGroup
	wg.Go(func() { <-ctx.Done(); m[1] = 1 })
	wg.Wait()
}
