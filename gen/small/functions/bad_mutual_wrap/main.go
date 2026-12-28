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
	var a, b func(int)
	ch := make(chan int)
	a = func(n int) {
		if n == 0 {
			<-ch
		}
		b(n - 1)
	}
	b = func(n int) { a(n) }
	<-ctx.Done()
	a(1)
}
