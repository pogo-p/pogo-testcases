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
	for i := 0; ; i += 2 {
		if i == 3 {
			break
		}
		n++
	}
	println(n, cap(c))
	<-ctx.Done()
}
