// want: hangs

package main

import (
	"context"
	"fmt"
	"log/slog"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	fs := []func(context.Context, slog.Record) error{}
	_ = fs
	hs := []any{}
	hs = append(hs, stuck{})
	<-ctx.Done()
	fmt.Println(hs...)
}

type stuck struct{}

func (stuck) String() string { select {} }
