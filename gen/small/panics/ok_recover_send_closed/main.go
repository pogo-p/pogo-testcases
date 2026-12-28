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
	ch := make(chan int, 1)
	defer func() { _ = recover() }()
	<-ctx.Done()
	close(ch)
	ch <- 1
}
