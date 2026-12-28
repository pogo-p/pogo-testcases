// want: exits

package main

import (
	"context"
	"os/signal"
	"sync"
	"syscall"
)

func main() {
	ctx, stop := signal.NotifyContext(context.Background(), syscall.SIGINT, syscall.SIGTERM)
	defer stop()
	_ = ctx
	c := make(chan int)
	end := sync.OnceValue(func() error { close(c); return nil })
	go func() { <-ctx.Done(); _ = end() }()
	<-ctx.Done()
	_ = end()
	<-c
}
