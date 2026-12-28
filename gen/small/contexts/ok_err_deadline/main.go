// want: exits

package main

import (
	"context"
	"errors"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c, cancel := context.WithTimeout(context.Background(), time.Millisecond)
	defer cancel()
	<-c.Done()
	if errors.Is(c.Err(), context.Canceled) {
		select {}
	}
	<-ctx.Done()
}
