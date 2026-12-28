// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	gen := func() <-chan int { c := make(chan int); go func() { <-ctx.Done() }(); return c }
	for range gen() {
	}
}
