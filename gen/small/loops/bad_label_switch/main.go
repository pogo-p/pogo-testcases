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
loop:
	for i := 0; ; i++ {
		switch i {
		case 2:
			break loop
		}
		c <- 1
	}
	<-ctx.Done()
}
