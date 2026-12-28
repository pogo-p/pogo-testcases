// want: hangs

package main

import (
	"context"
	"os/signal"
	"sync/atomic"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	var f atomic.Bool
	go func() { f.Store(true) }()
	<-ctx.Done()
	if f.Load() {
		select {}
	}
}
