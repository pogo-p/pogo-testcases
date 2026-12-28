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
	conns := map[int]bool{1: true}
	<-ctx.Done()
	for len(conns) > 0 {
		time.Sleep(10 * time.Millisecond)
	}
}
