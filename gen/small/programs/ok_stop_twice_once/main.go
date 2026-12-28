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
	quit := make(chan int)
	var o sync.Once
	end := func() { o.Do(func() { close(quit) }) }
	go func() { <-ctx.Done(); end() }()
	<-ctx.Done()
	end()
	<-quit
}
