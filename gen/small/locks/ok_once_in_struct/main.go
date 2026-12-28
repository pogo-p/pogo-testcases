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
	type c struct {
		o  sync.Once
		ch chan int
	}
	x := &c{ch: make(chan int)}
	<-ctx.Done()
	x.o.Do(func() { close(x.ch) })
	x.o.Do(func() { close(x.ch) })
	<-x.ch
}
