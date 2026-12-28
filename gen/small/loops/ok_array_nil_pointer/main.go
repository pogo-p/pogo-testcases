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
	c := make(chan int, 3)
	var a *[3]int
	for i := range a {
		_ = i
		c <- 1
	}
	<-ctx.Done()
}
