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
	t := time.NewTicker(time.Hour)
	for _, f := range []func(){t.Stop} {
		f()
	}
	<-ctx.Done()
}
