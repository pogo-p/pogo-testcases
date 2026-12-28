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
	session := func() error {
		select {
		case <-ctx.Done():
			return ctx.Err()
		case <-time.After(20 * time.Millisecond):
			return errors.New("lost")
		}
	}
	for ctx.Err() == nil {
		if err := session(); err != nil {
			time.Sleep(10 * time.Millisecond)
			continue
		}
	}
}
