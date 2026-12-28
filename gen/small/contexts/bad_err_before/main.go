// want: hangs, rarely

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	if ctx.Err() != nil {
		select {}
	}
	<-ctx.Done()
}
