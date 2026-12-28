// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

var few = len(os.Args) < 5

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	one := func(yield func(int) bool) { yield(1) }
	<-ctx.Done()
	func() {
		for range one {
			if ctx.Err() == nil {
				return
			}
		}
		select {}
	}()
}
