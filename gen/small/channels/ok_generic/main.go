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
	c := make(chan string, 1)
	put(c, "x")
	<-c
	<-ctx.Done()
}

func put[T any](c chan T, v T) { c <- v }
