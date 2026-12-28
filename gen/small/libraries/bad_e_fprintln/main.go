// want: hangs

package main

import (
	"context"
	"fmt"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	fmt.Fprintln(stuck{}, "x")
}

type stuck struct{}

func (stuck) Write(p []byte) (int, error) { select {} }
