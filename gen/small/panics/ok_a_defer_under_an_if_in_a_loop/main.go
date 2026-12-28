// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"sync"
	"syscall"
)

func once(ctx context.Context, first bool) {
	var mu sync.Mutex
	mu.Lock()
	if first {
		defer mu.Unlock()
	}
	<-ctx.Done()
}
func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	for range os.Args {
		once(ctx, len(os.Args) > 2)
	}
}
