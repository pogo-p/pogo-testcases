// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"sync/atomic"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var up atomic.Bool
	if len(os.Args) > 5 {
		up.Store(true)
	}
	<-ctx.Done()
	for !up.Load() {
		time.Sleep(time.Millisecond)
	}
}
