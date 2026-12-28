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
	c := make(chan int, 8)
	i := 0
again:
	go func() { c <- 1 }()
	i++
	if i < 2 {
		goto again
	}
	<-c
	<-c
	<-c
	<-ctx.Done()
}
