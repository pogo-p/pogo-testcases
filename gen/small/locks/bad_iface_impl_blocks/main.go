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
	var r io.Reader = blocker{}
	<-ctx.Done()
	_, _ = r.Read(nil)
}

type blocker struct{}

func (blocker) Read([]byte) (int, error) { select {} }
