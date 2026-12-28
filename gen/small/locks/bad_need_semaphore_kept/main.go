// want: hangs

package main

import (
	"context"
	"golang.org/x/sync/semaphore"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	s := semaphore.NewWeighted(1)
	go func() { s.Acquire(context.Background(), 1) }()
	<-ctx.Done()
	s.Acquire(context.Background(), 1)
}
