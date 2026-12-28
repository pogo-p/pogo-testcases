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
	defer func() { _ = recover() }()
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	defer close(make(chan int))
	<-ctx.Done()
}
