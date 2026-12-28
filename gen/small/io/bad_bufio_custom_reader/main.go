// want: hangs

package main

import (
	"context"
	"io"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	_, _ = io.ReadAll(blocker{})
}

type blocker struct{}

func (blocker) Read([]byte) (int, error) { select {} }
