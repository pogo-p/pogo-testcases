// want: crashes

package main

import (
	"context"
	"os"
	"os/signal"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int, len(os.Args)+2)
	d := make(chan int)
	go func() { c <- 1; c <- 1; c <- 1; close(d); close(d) }()
	<-ctx.Done()
}
