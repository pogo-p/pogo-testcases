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
	for range two {
		go func() { c <- 1 }()
	}
	<-c
	<-c
	<-c
	<-ctx.Done()
}
func two(yield func() bool) {
	if yield() {
		yield()
	}
}
