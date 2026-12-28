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
	var wg sync.WaitGroup
	for range len(os.Args) {
		wg.Add(1)
		go func() { defer wg.Done(); <-ctx.Done() }()
	}
	wg.Wait()
}
