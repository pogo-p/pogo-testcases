// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	seq := func(yield func(int) bool) {
		for i := 0; i < 2; i++ {
			if !yield(i) {
				return
			}
		}
		select {}
	}
	<-ctx.Done()
	for range seq {
	}
}
