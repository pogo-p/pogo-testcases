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
	i := 0
	for i < 3 {
		i := i
		i++
		n++
	}
	println(n, cap(c))
	<-ctx.Done()
}
