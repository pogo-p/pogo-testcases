// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func once(yield func(int) bool) { yield(1) }

func work(ctx context.Context) {
	for range once {
		if ctx.Err() == nil {
			return
		}
	}
	select {}
}

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	<-ctx.Done()
	work(ctx)
}
