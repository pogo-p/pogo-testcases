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
	down(c, 3)
	<-ctx.Done()
}
func down(c chan int, n int) {
	if n == 0 {
		return
	}
	c <- 1
	down(c, n-1)
}
