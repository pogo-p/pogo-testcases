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
	c := make(chan int, 2)
	for range three {
		c <- 1
	}
	<-ctx.Done()
}
func three(yield func() bool) {
	for range 3 {
		if !yield() {
			return
		}
	}
}
