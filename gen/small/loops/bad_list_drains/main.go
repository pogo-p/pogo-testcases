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
	xs := []int{1, 2, 3}
	for len(xs) > 0 {
		xs = xs[1:]
		c <- 1
	}
	<-ctx.Done()
}
