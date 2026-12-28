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
	done := make(chan int)
	go func() { select {} }()
	<-ctx.Done()
	select {
	case <-done:
	case <-time.After(100 * time.Millisecond):
	}
}
