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
	c := make(chan int, 2)
	for i := range three {
		if i == 1 {
			continue
		}
		c <- 1
	}
	<-ctx.Done()
}
func three(yield func(int) bool) {
	for i := range 3 {
		if !yield(i) {
			return
		}
	}
}
