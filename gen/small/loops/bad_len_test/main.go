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
	for i := 0; i < len(xs); i++ {
		c <- 1
	}
	<-ctx.Done()
}

var xs = []int{1, 2, 3}
