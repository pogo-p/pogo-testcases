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
	c := make(chan bool, 1)
	c <- true
	if !<-c {
		select {}
	}
	<-ctx.Done()
}
