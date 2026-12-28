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
	work(c, []int{1, 2, 3})
	<-ctx.Done()
}
func work(c chan int, xs []int) {
	for range xs {
		c <- 1
	}
}
