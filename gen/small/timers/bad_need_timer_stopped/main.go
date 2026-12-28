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
	t := time.NewTimer(time.Second)
	go func() { t.Stop() }()
	<-ctx.Done()
	<-t.C
}
