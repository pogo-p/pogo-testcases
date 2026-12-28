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
	for i := 0; ; i++ {
		if i == 3 {
			break
		}
		c <- 1
	}
	<-ctx.Done()
}
