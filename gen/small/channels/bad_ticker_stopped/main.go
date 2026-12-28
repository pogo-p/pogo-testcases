// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	t := time.NewTicker(time.Millisecond)
	t.Stop()
	<-ctx.Done()
	for range t.C {
	}
}
