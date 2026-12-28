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
	for i := range 3 {
		switch i {
		case 1:
			break
		}
		c <- 1
	}
	<-ctx.Done()
}
