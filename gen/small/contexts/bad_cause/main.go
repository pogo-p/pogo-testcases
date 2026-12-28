// want: hangs

package main

import (
	"context"
	"errors"
	"os"
	"os/signal"
	"syscall"
)

var errStop = errors.New("stop")

func main() {
	sig := make(chan os.Signal, 1)
	signal.Notify(sig, syscall.SIGTERM)
	ctx, cancel := context.WithCancelCause(context.Background())
	<-sig
	cancel(errStop)
	if context.Cause(ctx) == errStop {
		select {}
	}
}
