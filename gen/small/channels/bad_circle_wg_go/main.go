// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	_ = ctx
	var a, b sync.WaitGroup
	a.Add(1)
	b.Go(func() { <-ctx.Done(); a.Wait() })
	go func() { defer a.Done(); <-ctx.Done(); b.Wait() }()
	b.Wait()
}
