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
	for range three {
		c <- 1
		break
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
