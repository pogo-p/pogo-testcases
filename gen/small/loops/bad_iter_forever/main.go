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
	for range ever {
		n++
	}
	println(n, cap(c))
	<-ctx.Done()
}
func ever(yield func() bool) {
	for yield() {
	}
}
