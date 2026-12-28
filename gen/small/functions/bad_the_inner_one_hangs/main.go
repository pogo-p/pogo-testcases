// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func runAll(ctx context.Context, tasks ...func(context.Context)) {
	var wg sync.WaitGroup
	for _, t := range tasks {
		wg.Go(func() { t(ctx) })
	}
	wg.Wait()
}

func serve(ctx context.Context) { runAll(ctx, leaf) }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	runAll(ctx, serve)
}

func leaf(ctx context.Context) { <-ctx.Done(); select {} }
