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
	x := &wr{Writer: stuck{}}
	<-ctx.Done()
	x.Write(nil)
}

type wr struct{ io.Writer }
type stuck struct{}

func (stuck) Write(p []byte) (int, error) { select {} }
