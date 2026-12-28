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
	i := 0
	for {
		if i == 3 {
			break
		}
		i++
		c <- 1
	}
	<-ctx.Done()
}
