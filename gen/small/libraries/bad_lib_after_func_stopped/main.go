// want: hangs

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

	done := make(chan struct{})
	t := time.AfterFunc(time.Hour, func() { close(done) })
	t.Stop()
	<-ctx.Done()
	<-done
}
