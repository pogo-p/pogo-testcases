// want: hangs

package main

import (
	"context"
	"os/signal"
	"slices"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	hit := false
	slices.ContainsFunc([]int{1}, func(int) bool { hit = true; return true })
	<-ctx.Done()
	if hit {
		select {}
	}
}
