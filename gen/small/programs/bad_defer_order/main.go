// want: hangs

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
	d := make(chan int)
	c, cancel := context.WithCancel(context.Background())
	defer cancel()
	defer func() { <-d }()
	go func() { <-c.Done(); close(d) }()
	<-ctx.Done()
}
