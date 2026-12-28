// want: exits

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
	c := make(chan int, 3)
	<-ctx.Done()
	for i := range 3 {
		if len(os.Args) > 5+i {
			continue
		}
		c <- 1
	}
}
