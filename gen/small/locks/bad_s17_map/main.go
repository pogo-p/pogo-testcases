// want: hangs

package main

import (
	"context"
	"golang.org/x/sync/semaphore"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	m := map[string]*semaphore.Weighted{"a": semaphore.NewWeighted(1), "b": semaphore.NewWeighted(1)}
	k := os.Args[0]
	if k != "b" {
		k = "a"
	}
	m[k].Acquire(ctx, 1)
	<-ctx.Done()
	m["a"].Acquire(context.Background(), 1)
}
