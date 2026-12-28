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
	c := make(chan int, 1)
	c <- 7
	if v, ok := <-c; !ok || v != 7 {
		select {}
	}
	<-ctx.Done()
}
