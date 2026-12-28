// want: hangs

package main

import (
	"context"
	"os/signal"
	"runtime"
	"sync/atomic"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var stopped atomic.Bool
	<-ctx.Done()
	for !stopped.Load() {
		runtime.Gosched()
	}
}
