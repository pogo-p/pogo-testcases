// want: hangs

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
	c := make(chan int)
	next, end := iter.Pull2(func(yield func(int, int) bool) {
		if yield(1, 2) {
			<-c
		}
	})
	defer end()
	next()
	<-ctx.Done()
	next()
}
