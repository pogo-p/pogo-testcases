// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"slices"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	s := []int{1, len(os.Args)}
	<-ctx.Done()
	for !slices.Contains(s, 77) {
		time.Sleep(time.Millisecond)
	}
}
