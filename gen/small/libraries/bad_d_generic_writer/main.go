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
	fmt.Fprintln(stuck[int]{}, "x")
}

type stuck[T any] struct{}

func (stuck[T]) Write(p []byte) (int, error) { select {} }
