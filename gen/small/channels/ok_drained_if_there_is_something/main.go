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
	t := time.NewTimer(1)
	<-t.C
	<-ctx.Done()
	if !t.Stop() {
		select {
		case <-t.C:
		default:
		}
	}
	t.Reset(1)
	<-t.C
}
