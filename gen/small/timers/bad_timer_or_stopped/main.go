// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
	"time"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	t := time.NewTimer(time.Hour)
	t.Stop()
	c := t.C
	if len(os.Args) > 1 {
		c = time.After(time.Millisecond)
	}
	<-ctx.Done()
	<-c
}
