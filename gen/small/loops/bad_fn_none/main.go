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
	for range none {
		c <- 1
	}
	<-c
	<-ctx.Done()
}
func none(func() bool) {}
