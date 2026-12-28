// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	sem := make(chan struct{}, 3)
	for ctx.Err() == nil {
		select {
		case sem <- struct{}{}:
			go func() { defer func() { <-sem }(); time.Sleep(time.Millisecond) }()
		case <-ctx.Done():
		}
	}
	for range cap(sem) {
		sem <- struct{}{}
	}
}
