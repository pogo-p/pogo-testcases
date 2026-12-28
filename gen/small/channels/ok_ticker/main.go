// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	t := time.NewTicker(time.Millisecond)
	defer t.Stop()
	<-t.C
	<-t.C
	<-ctx.Done()
}
