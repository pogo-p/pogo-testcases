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
	a, b, c, d, e, f := make(chan int), make(chan int), make(chan int), make(chan int), make(chan int), make(chan int)
	for {
		select {
		case <-a:
			a = nil
		case <-b:
			b = nil
		case <-c:
			c = nil
		case <-d:
			d = nil
		case <-e:
			e = nil
		case <-f:
			f = nil
		case <-ctx.Done():
			return
		}
	}
}
