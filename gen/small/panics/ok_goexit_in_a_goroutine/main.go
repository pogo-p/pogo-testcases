// want: exits

package main

import (
	"context"
	"os/signal"
	"runtime"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var wg sync.WaitGroup
	wg.Go(func() { <-ctx.Done(); runtime.Goexit() })
	wg.Wait()
}
