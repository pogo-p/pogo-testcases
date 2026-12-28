// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	var e interface{ Err() error } = ctx
	if len(os.Args) < 5 {
		e = ours{}
	}
	<-ctx.Done()
	if e.Err() == nil {
		select {}
	}
}

type ours struct{}

func (ours) Err() error { return nil }
