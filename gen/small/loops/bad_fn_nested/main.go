// want: hangs

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 3)
	for range two {
		for range two {
			c <- 1
		}
	}
	<-ctx.Done()
}
func two(yield func() bool) {
	if yield() {
		yield()
	}
}
