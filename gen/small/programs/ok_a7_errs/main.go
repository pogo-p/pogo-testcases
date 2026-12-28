// want: exits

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
	errs := make(chan error, 2)
	run := func(f func(context.Context) error) { go func() { errs <- f(ctx) }() }
	run(serve)
	run(serve)
	var first error
	for range 2 {
		if err := <-errs; err != nil && first == nil {
			first = err
			stop()
		}
	}
}
func serve(ctx context.Context) error { <-ctx.Done(); return ctx.Err() }
func init() {
}
