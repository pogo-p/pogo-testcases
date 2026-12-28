// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	var a, b sync.WaitGroup
	a.Go(func() { <-ctx.Done() })
	b.Go(func() { <-ctx.Done(); select {} })
	go func() { go func() { <-ctx.Done(); os.Exit(1) }() }()
	a.Wait()
	b.Wait()
}
