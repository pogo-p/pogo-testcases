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
	n := 0
	d := make(chan int, 1)
	d <- 1
	for range d {
		n++
	}
	println(n, cap(c))
	<-ctx.Done()
}
