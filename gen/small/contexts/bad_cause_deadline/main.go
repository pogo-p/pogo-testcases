// want: hangs

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"syscall"
	"time"
)

var errLate, errStop = errors.New("late"), errors.New("stop")

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	up, cancel := context.WithTimeoutCause(context.Background(), time.Millisecond, errLate)
	defer cancel()
	ctx, stop := context.WithCancelCause(up)
	<-ctx.Done()
	stop(errStop)
	<-sig
	if context.Cause(ctx) == errLate {
		select {}
	}
}
