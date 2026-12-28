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
	c := make(chan int, 8)
	for range make([]int, 0, 3) {
		c <- 1
	}
	<-c
	<-ctx.Done()
}
