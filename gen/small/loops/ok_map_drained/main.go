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
	m := map[int]int{1: 1, 2: 2}
	<-ctx.Done()
	for len(m) > 0 {
		for k := range m {
			delete(m, k)
			break
		}
		time.Sleep(time.Millisecond)
	}
}
