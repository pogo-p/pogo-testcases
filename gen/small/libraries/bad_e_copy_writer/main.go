// want: hangs

package main

import (
	"context"
	"io"
	"os/signal"
	"strings"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	io.Copy(stuck{}, strings.NewReader("x"))
}

type stuck struct{}

func (stuck) Write(p []byte) (int, error) { select {} }
