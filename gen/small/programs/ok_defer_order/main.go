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
	d := make(chan int)
	c, cancel := context.WithCancel(context.Background())
	defer func() { <-d }()
	defer cancel()
	go func() { <-c.Done(); close(d) }()
	<-ctx.Done()
}
