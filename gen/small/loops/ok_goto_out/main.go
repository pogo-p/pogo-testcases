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
	for i := 0; ; i++ {
		if i == 2 {
			goto out
		}
		c <- 1
	}
out:
	<-ctx.Done()
}
