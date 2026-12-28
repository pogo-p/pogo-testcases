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
	c2, cancel := context.WithCancelCause(ctx)
	go func() { time.Sleep(time.Hour); cancel(errors.New("x")) }()
	<-c2.Done()
	_ = context.Cause(c2)
}
