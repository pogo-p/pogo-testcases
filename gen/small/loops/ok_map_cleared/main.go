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
	m := map[int]int{1: 1, 2: 2}
	for range m {
		clear(m)
		c <- 1
	}
	<-ctx.Done()
}
