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
	a, b := make(chan int, 2), make(chan int, 2)
	<-ctx.Done()
	func() {
		for _, f := range []func(){func() { a <- 1 }, func() { b <- 1 }} {
			for range 2 {
				defer f()
			}
		}
	}()
}
