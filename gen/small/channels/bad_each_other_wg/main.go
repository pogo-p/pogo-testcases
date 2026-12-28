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
	var a, b sync.WaitGroup
	a.Add(1)
	b.Add(1)
	go func() { defer a.Done(); <-ctx.Done(); b.Wait() }()
	go func() { defer b.Done(); <-ctx.Done(); a.Wait() }()
	a.Wait()
}
