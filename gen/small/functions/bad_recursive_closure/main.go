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
	var f func(int)
	f = func(n int) {
		if n == 0 {
			select {}
		}
		f(n - 1)
	}
	<-ctx.Done()
	f(2)
}
