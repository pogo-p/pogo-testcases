// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c, cancel := context.WithCancel(context.Background())
	cancel()
	c, cancel = context.WithCancel(ctx)
	defer cancel()
	<-c.Done()
}
