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
	mk := func() func() { t := time.NewTicker(time.Hour); return t.Stop }
	f := mk()
	defer f()
	<-ctx.Done()
}
