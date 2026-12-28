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
	for i := 0; 3 != i; i += 2 {
		n++
	}
	println(n)
	<-ctx.Done()
}
