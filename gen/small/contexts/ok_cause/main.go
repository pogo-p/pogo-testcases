// want: exits

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"syscall"
)

var errStop, errOther = errors.New("stop"), errors.New("other")

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	up, stop := context.WithCancelCause(context.Background())
	ctx, cancel := context.WithCancelCause(context.WithValue(up, 1, 2))
	early := context.Cause(ctx)
	<-sig
	stop(errStop)
	cancel(errOther)
	alone, end := context.WithCancel(context.Background())
	end()
	if early != nil || context.Cause(ctx) != errStop || context.Cause(alone) != context.Canceled {
		select {}
	}
}
