// want: exits

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	_ = ctx
	child, cc := context.WithCancel(ctx)
	defer cc()
	<-ctx.Done()
	for child.Err() == nil {
		time.Sleep(1)
	}
}
