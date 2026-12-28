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
	work(c, 3)
	<-ctx.Done()
}
func work(c chan int, n int) {
	for range n {
		c <- 1
	}
}
