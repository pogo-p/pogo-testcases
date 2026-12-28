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
	for _, x := range []int{1, 0, 1} {
		if x == 0 {
			continue
		}
		c <- 1
	}
	<-ctx.Done()
}
