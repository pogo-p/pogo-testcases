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
	i := 0
	less := func() bool { i++; return i <= 3 }
	for less() {
		c <- 1
	}
	<-ctx.Done()
}
