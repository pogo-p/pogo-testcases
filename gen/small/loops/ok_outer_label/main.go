// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 1)
outer:
	for range two {
		for range two {
			c <- 1
			break outer
		}
	}
	<-ctx.Done()
}
func two(yield func() bool) {
	if yield() {
		yield()
	}
}
