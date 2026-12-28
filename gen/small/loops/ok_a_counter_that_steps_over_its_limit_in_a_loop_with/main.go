// want: exits

package main

import (
	"context"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	<-ctx.Done()
	n := 0
	for i := 0; i != 3; i += 2 {
		if i > 6 {
			break
		}
		n++
	}
	println(n)
}
