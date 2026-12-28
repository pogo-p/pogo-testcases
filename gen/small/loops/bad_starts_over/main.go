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
	n := 0
	for i := 0; i < 3; i++ {
		n++
		i = 0
	}
	println(n)
	<-ctx.Done()
}
