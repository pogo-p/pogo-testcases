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
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	call := func() error { return errors.New("x") }
	d := time.Millisecond
	for {
		if call() == nil {
			break
		}
		select {
		case <-ctx.Done():
			return
		case <-time.After(d):
			d = min(2*d, 50*time.Millisecond)
		}
	}
}
