// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func give(c chan int) { c <- 8 }

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGTERM)
	defer stop()
	c := make(chan int, 2)
	if cap(c) != 2 {
		select {}
	}
	<-ctx.Done()
}
