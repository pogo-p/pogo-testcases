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
	var f func()
	for i := range 2 {
		if f != nil {
			f()
		}
		if i == 0 {
			f = func() { select {} }
		}
	}
}
