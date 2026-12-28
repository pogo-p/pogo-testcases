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
	c := make(chan int)
	go put(c)
	get(c)
	<-ctx.Done()
}

func put(c chan<- int) { c <- 1; close(c) }
func get(c <-chan int) {
	for range c {
	}
}
