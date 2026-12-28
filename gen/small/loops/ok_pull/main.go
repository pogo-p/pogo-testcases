// want: exits

package main

import (
	"context"
	"iter"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 2)
	next, end := iter.Pull(two)
	for {
		if _, ok := next(); !ok {
			break
		}
		c <- 1
	}
	end()
	<-ctx.Done()
}
func two(yield func(int) bool) { _ = yield(1) && yield(2) }
