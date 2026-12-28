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
	for {
		n++
		if n == -1 {
			break
		}
	}
	println(n)
	<-ctx.Done()
}
