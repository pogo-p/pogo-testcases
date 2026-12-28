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
	m, n := map[int]bool{1: true}, map[int]bool{}
	<-ctx.Done()
	for len(m) > 0 {
		delete(n, 1)
		time.Sleep(time.Millisecond)
	}
}
