// want: exits

package main

import (
	"context"
	"maps"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 2)
	for range maps.Keys(map[int]int{1: 1, 2: 2}) {
		c <- 1
	}
	<-ctx.Done()
}
