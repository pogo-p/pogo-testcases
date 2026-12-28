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
	ls := []func(){func() { <-ctx.Done() }}
	if len(os.Args) > 5 {
		ls = append(ls, func() {})
	}
	ls = append(ls, func() { <-ctx.Done() })
	for i, f := range ls {
		if i == 1 {
			select {}
		}
		f()
	}
}
