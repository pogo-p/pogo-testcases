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
	m := map[int]int{1: 1, 2: 2}
	for k := range m {
		delete(m, k)
		c <- 1
	}
	<-ctx.Done()
}
