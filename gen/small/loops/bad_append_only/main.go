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
	m := []int{1}
	<-ctx.Done()
	for len(m) > 0 {
		m = append(m, 1)
		time.Sleep(time.Millisecond)
	}
}
