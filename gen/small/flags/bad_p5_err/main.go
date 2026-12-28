// want: hangs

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
	x, cancel := context.WithCancel(context.Background())
	_ = cancel
	<-ctx.Done()
	for x.Err() == nil {
		time.Sleep(time.Millisecond)
	}
}
