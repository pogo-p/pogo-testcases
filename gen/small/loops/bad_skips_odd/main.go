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
	c := make(chan int, 1)
	for i := range 4 {
		if i%2 == 1 {
			continue
		}
		c <- 1
	}
	<-ctx.Done()
}
