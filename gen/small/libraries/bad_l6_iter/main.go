// want: hangs

package main

import (
	"context"
	"maps"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	for range maps.Keys(map[int]int{1: 1}) {
		select {}
	}
}
