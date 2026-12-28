// want: exits

package main

import (
	"context"
	"maps"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	m := map[int]bool{1: true}
	<-ctx.Done()
	for k := range maps.Keys(m) {
		if k > 5 {
			return
		}
		time.Sleep(time.Millisecond)
	}
}
