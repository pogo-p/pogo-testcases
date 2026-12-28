// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), os.Interrupt, syscall.SIGTERM)
	defer stop()
	next := func(n int) func() {
		if n > 0 {
			return func() { select {} }
		}
		return nil
	}
	<-ctx.Done()
	for f := next(1); f != nil; f = nil {
		f()
	}
}
