// want: hangs

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, 2)
	<-ctx.Done()
	for i := 0; i < 3; i++ {
		if len(os.Args) > 5 {
			c <- 1
			continue
		}
		c <- 2
	}
}
