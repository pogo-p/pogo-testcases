// want: crashes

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
	c, d := make(chan int, 100), make(chan int)
	go func() { c <- 1; c <- 1; close(d); close(d) }()
	<-ctx.Done()
}
