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
	c := make(chan int, 3)
	again := true
	for i := 0; i < 3; i++ {
		c <- 1
		if i == 0 && again {
			again = false
			i = -1
		}
	}
	<-ctx.Done()
}
