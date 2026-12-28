// want: exits

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c, cancel := context.WithCancel(context.Background())
	<-ctx.Done()
	cancel()
	if !errors.Is(c.Err(), context.Canceled) {
		select {}
	}
}
