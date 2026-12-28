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
	t := time.NewTimer(10 * time.Millisecond)
	<-t.C
	<-ctx.Done()
	if !t.Stop() {
		<-t.C
	}
}
